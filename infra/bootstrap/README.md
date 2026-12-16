![QuizX Bootstrap (IAM foundation) banner](../../docs/images/quizx-aws-v4-bootstrap-banner.png)

# QuizX bootstrap (IAM foundation)

This Terraform stack runs **once per account, before any other
infrastructure**. It creates the identities and least-privilege policies that
the main stack ([`infra/terraform`](../terraform/)) and the EKS cluster depend
on, and it connects GitHub Actions to AWS through OIDC.

Bootstrap is kept separate from the main stack because the two need very
different privileges:

| Stack             | Runs as                          | Can change                                       |
| ----------------- | -------------------------------- | ------------------------------------------------ |
| `infra/bootstrap` | A tightly scoped bootstrap role  | The project's IAM roles, policies, OIDC trust    |
| `infra/terraform` | The **GitHub runner role**       | Platform resources (VPC, ALB, EKS, RDS, SQS ...) |

The main stack cannot write IAM for its own role. It can only do what
bootstrap granted it.

## What it creates

```mermaid
flowchart LR
    subgraph GitHub
        GA[GitHub Actions job]
        ENV[Environment<br/>quizx-env-sandbox<br/>+ AWS_ACCOUNT_ID secret]
    end

    subgraph AWS IAM
        OIDC[OIDC provider<br/>token.actions.githubusercontent.com]
        RUNNER[github_runner role<br/>per-service policies]
        EKS[eks_service role]
        NODE[eks_node_group_service role]
    end

    GA -- short-lived OIDC token --> OIDC
    OIDC -- AssumeRoleWithWebIdentity --> RUNNER
    RUNNER -- iam:PassRole --> EKS
    RUNNER -- iam:PassRole --> NODE
```

| Resource                                     | File                 | Purpose                                                            |
| -------------------------------------------- | -------------------- | ------------------------------------------------------------------ |
| `aws_iam_openid_connect_provider.github`     | `iam-roles.tf`       | Trusts GitHub's OIDC issuer, so no AWS keys are stored in GitHub   |
| `aws_iam_role.github_runner`                 | `iam-roles.tf`       | Role that CI assumes to provision the platform                     |
| `aws_iam_role.eks_service`                   | `iam-roles.tf`       | EKS control plane role                                             |
| `aws_iam_role.eks_node_group_service`        | `iam-roles.tf`       | EKS worker node role (EC2)                                         |
| 13 × `aws_iam_policy.github_runner_*`        | `iam-policies.tf`    | State, deployment checks, and one policy per AWS service           |
| AWS-managed EKS policy attachments           | `iam-policies.tf`    | Cluster, worker, CNI and pull-only ECR policies                    |
| `github_repository_environment`              | `github.tf`          | Deployment environment, limited by custom branch policies          |
| `github_actions_environment_secret`          | `github.tf`          | Exposes `AWS_ACCOUNT_ID` to that environment                       |

The EKS role ARNs are exported as outputs and read by `infra/terraform`
through `terraform_remote_state`.

## Least-privilege design

Every provisioning policy combines several of these guardrails:

| Guardrail                 | Mechanism                                                                                                                      |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| Federated identity        | CI authenticates with GitHub OIDC. The trust policy pins the repository by its immutable owner and repository IDs.            |
| Account lock              | The AWS provider's `allowed_account_ids` refuses to run against any other account.                                            |
| Region lock               | `aws:RequestedRegion` / `ec2:Region` must equal the deployment region.                                                         |
| Name scope                | ARNs limited to `<name_prefix>-*` (SQS, ECR, EKS).                                                                             |
| Tag scope                 | Where supported (SQS, ACM, security groups), create calls require and manage calls check `Project`/`Environment`/`ManagedBy`. |
| Controlled `iam:PassRole` | Only the two bootstrap EKS roles, and only to `eks` or `ec2`.                                                                  |
| Service-linked roles      | `iam:CreateServiceLinkedRole` only for the ELB, API Gateway, RDS and EKS services.                                             |
| Exact state objects       | The state policy covers only the main stack's state object and its lock file.                                       |
| No message access         | The runner manages queue lifecycle only. It cannot send or read messages.                                                      |

Policies are split per service, so each one is small enough to review on its
own and stays within IAM's managed-policy size limit.

## Files

The layout follows the [HashiCorp style guide](https://developer.hashicorp.com/terraform/language/style#file-names).

| File                                      | Purpose                                                              |
| ----------------------------------------- | -------------------------------------------------------------------- |
| `terraform.tf`                            | Terraform and provider version constraints, S3 backend.              |
| `providers.tf`                            | AWS provider (account lock, default tags) and GitHub provider notes. |
| `variables.tf`                            | Inputs: account ID and state bucket, both validated.                 |
| `locals.tf`                               | Project settings, naming prefix, state keys, standard tags.          |
| `github.tf`                               | Repository lookups, OIDC subject, deployment environment, secret.    |
| `iam-roles.tf`                            | OIDC provider and the three IAM roles with their trust policies.     |
| `iam-policies.tf`                         | Managed policies and their attachments.                              |
| `iam-policy-documents.tf`                 | The policy JSON, kept separate for easy review.                      |
| `moved.tf`                                | `moved` blocks that record resource renames in state.                |
| `outputs.tf`                              | EKS role ARNs for the main stack.                                    |
| `terraform.tfvars.example`                | Template for the git-ignored `terraform.tfvars`.                     |
| `backend.hcl.example`                     | Template for the git-ignored `backend.hcl`.                          |
| `bootstrap-principal-policy.json.example` | Example permissions for the identity that runs bootstrap.            |

## Running it

### Prerequisites

1. An S3 bucket for Terraform state (versioned, encrypted). This is the only
   resource created by hand.
2. AWS credentials for an identity that may manage this stack's IAM resources
   (see `bootstrap-principal-policy.json.example`).
3. A `GITHUB_TOKEN` allowed to manage environments and secrets on the
   repository, for the GitHub provider.

### From a workstation

```bash
cd infra/bootstrap
cp backend.hcl.example backend.hcl            # fill in the state bucket
cp terraform.tfvars.example terraform.tfvars  # fill in account ID and bucket
export GITHUB_TOKEN=...                       # for the GitHub provider

terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

`backend.hcl` and `terraform.tfvars` are git-ignored. Commit only the
`.example` templates.

### CI

[`bootstrap.yml`](../../.github/workflows/bootstrap.yml) checks this stack on
every change under `infra/bootstrap/`: `terraform init -backend=false`,
`fmt -check` and `validate`.

## Order of operations

**Deploy**

1. Create the state bucket (see Prerequisites).
2. Apply **this stack**.
3. Apply `infra/terraform`, which runs as the GitHub runner role created here.

**Teardown** runs in reverse: destroy `infra/terraform` first, then this
stack. Bootstrap must go last because the platform depends on its roles. For
example, an EKS managed node group attaches the node role to an instance
profile, and IAM will not delete the role while that node group exists.

## Notes for reviewers

- **State locking** uses S3-native lock objects (`use_lockfile`), so CI and a
  workstation can never write the state at the same time, and no DynamoDB
  table is needed.
- **Workload permissions** for the services (SQS access, for example) are
  intentionally not defined here. They belong with the EKS workload identity
  (Pod Identity or IRSA), which can only be trusted once the cluster exists.
- **Renames** are recorded in `moved.tf`, so renamed resources are moved in
  state instead of being destroyed and re-created.
