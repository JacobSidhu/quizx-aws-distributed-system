![QuizX Bootstrap (IAM foundation) banner](../../docs/images/quizx-aws-v4-bootstrap-banner.png)

# QuizX bootstrap (IAM foundation)

This Terraform stack runs **once per account, before any other
infrastructure**. It connects GitHub Actions to AWS through OIDC, and it creates
the IAM roles and least-privilege policies that the main stack
([`infra/terraform`](../terraform/)) and the EKS cluster depend on.

Bootstrap is kept separate from the main stack because the two need very
different privileges:

| Stack             | Runs as                                     | Can change                                       |
| ----------------- | ------------------------------------------- | ------------------------------------------------ |
| `infra/bootstrap` | The operator's own, tightly scoped identity | The project's IAM roles, policies, OIDC trust    |
| `infra/terraform` | The **GitHub runner role** created here     | Platform resources (VPC, ALB, EKS, RDS, SQS ...) |

The main stack cannot write IAM for its own role. It can only do what
bootstrap granted it.

## What it creates

```mermaid
flowchart LR
    subgraph GitHub
        GA[GitHub Actions job]
        ENV[Environment quizx-env-sandbox<br/>secrets AWS_ACCOUNT_ID, AWS_DEPLOY_ROLE_ARN,<br/>CLUSTER_BUCKET_NAME, CLUSTER_BUCKET_KEY]
    end

    subgraph AWS IAM
        OIDC[OIDC provider<br/>token.actions.githubusercontent.com]
        RUNNER[github_runner role<br/>state, deployment and<br/>per-service policies]
        EKS[eks_service role<br/>AmazonEKSClusterPolicy]
        NODE[eks_node_group_service role<br/>worker, CNI, ECR pull-only]
    end

    GA -- short-lived OIDC token --> OIDC
    OIDC -- AssumeRoleWithWebIdentity --> RUNNER
    RUNNER -- iam:PassRole --> EKS
    RUNNER -- iam:PassRole --> NODE
```

### AWS

| Resource                                       | File              | Purpose                                                         |
| ---------------------------------------------- | ----------------- | --------------------------------------------------------------- |
| `aws_iam_role.github_runner`                   | `iam-roles.tf`    | Role that CI assumes to run `infra/terraform`                   |
| `aws_iam_role.eks_service`                     | `iam-roles.tf`    | EKS control plane role, trusted by `eks.amazonaws.com`          |
| `aws_iam_role.eks_node_group_service`          | `iam-roles.tf`    | EKS worker node role, trusted by `ec2.amazonaws.com`            |
| 13 × `aws_iam_policy.github_runner_*`          | `iam-policies.tf` | Customer-managed policies for the runner role (see below)       |
| `aws_iam_role_policy_attachment.github_runner` | `iam-policies.tf` | Attaches all 13 policies to the runner role (`for_each`)        |
| 4 × `aws_iam_role_policy_attachment.eks_*`     | `iam-policies.tf` | AWS-managed EKS cluster, worker, CNI and ECR pull-only policies |

### GitHub

| Resource                                                         | File        | Purpose                                                                           |
| ---------------------------------------------------------------- | ----------- | --------------------------------------------------------------------------------- |
| `github_repository_environment.quizx_env_sandbox`                | `github.tf` | Deployment environment, limited by custom branch policies                         |
| `github_repository_environment_deployment_policy.main`           | `github.tf` | Allows `main` to deploy to that environment                                       |
| `github_repository_environment_deployment_policy.feature_aws_v4` | `github.tf` | Allows `feature/aws-v4` to deploy to that environment                             |
| `github_actions_environment_secret.aws_account_id`               | `github.tf` | Exposes `AWS_ACCOUNT_ID` to workflows in that environment                         |
| `github_actions_environment_secret.aws_deploy_role_arn`          | `github.tf` | Exposes the runner role ARN as `AWS_DEPLOY_ROLE_ARN`                              |
| `github_actions_environment_secret.cluster_bucket_name`          | `github.tf` | Exposes the cluster state bucket as `CLUSTER_BUCKET_NAME`                         |
| `github_actions_environment_secret.cluster_bucket_key`           | `github.tf` | Exposes the cluster state key as `CLUSTER_BUCKET_KEY`                             |
| `github_actions_environment_secret.eks_cluster_role_arn`         | `github.tf` | Exposes the control plane role as `EKS_CLUSTER_ROLE_ARN`                          |
| `github_actions_environment_secret.eks_node_role_arn`            | `github.tf` | Exposes the node role as `EKS_NODE_ROLE_ARN`                                      |
| `github_actions_environment_variable.ecr_registry`               | `github.tf` | Exposes the registry address as `ECR_REGISTRY`                                    |
| `github_actions_environment_variable.aws_region`                 | `github.tf` | Exposes the region as `AWS_REGION`                                                |
| 5 × `aws_ecr_repository.service`                                 | `ecr.tf`    | One image repository per service, `quizx/<service>`: immutable tags, scan on push |
| 5 × `aws_ecr_lifecycle_policy.service`                           | `ecr.tf`    | Expires untagged images after 7 days and keeps the 30 most recent                 |
| `data.github_user.this`, `data.github_repository.this`           | `github.tf` | Looks up the immutable owner and repository IDs                                   |

### GitHub runner policies

One policy per concern, so each can be reviewed on its own and stays within
IAM's managed-policy size limit. The JSON lives in `iam-policy-documents.tf`.

| Policy (`aws_iam_policy.`)              | Grants                                                                                                                     |
| --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| `github_runner_terraform_state`         | List, read and write the main stack's state object, and manage its `.tflock` lock object                                   |
| `github_runner_deployment`              | Wait for the project's ACM certificate, find security groups, open and close temporary SSH rules on tagged security groups |
| `github_runner_ec2`                     | EC2 instances, VPC, subnets, routing, security groups, key pairs                                                           |
| `github_runner_vpcendpoint`             | VPC endpoints                                                                                                              |
| `github_runner_elbv2`                   | Application Load Balancers, target groups, listeners, rules                                                                |
| `github_runner_apigateway`              | API Gateway resources                                                                                                      |
| `github_runner_acm`                     | Request and manage tagged ACM certificates                                                                                 |
| `github_runner_sqs`                     | Queue lifecycle for `<name_prefix>-*` queues (no message access)                                                           |
| `github_runner_rds`                     | RDS instances, subnet groups, snapshots                                                                                    |
| `github_runner_ecr`                     | Image push to the `quizx/<service>` repositories (no repository management)                                                |
| `github_runner_eks`                     | `<name_prefix>-*` clusters and node groups, and passing the two EKS roles                                                  |
| `github_runner_service_linked_roles`    | First-use creation of the ELB and API Gateway service-linked roles                                                         |
| `github_runner_rds_service_linked_role` | First-use creation of the RDS service-linked role                                                                          |

## Least-privilege design

The policies combine these guardrails:

| Guardrail                 | Mechanism                                                                                                                                                                              |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Federated identity        | CI authenticates with GitHub OIDC. The token's `sub` must name this repository by its immutable owner and repository IDs, and the job must run in the `quizx-env-sandbox` environment. |
| Account lock              | The AWS provider's `allowed_account_ids` refuses to run against any other account.                                                                                                     |
| Region lock               | `aws:RequestedRegion` / `ec2:Region` must equal the deployment region.                                                                                                                 |
| Name scope                | ARNs limited to `<name_prefix>-*` (SQS, EKS) or to the exact repositories (ECR).                                                                                                       |
| Tag scope                 | Where supported (SQS, ACM, security groups), create calls require and manage calls check `Project`/`Environment`/`ManagedBy`.                                                          |
| Controlled `iam:PassRole` | Only the two bootstrap EKS roles, and only to `eks` or `ec2`.                                                                                                                          |
| Service-linked roles      | `iam:CreateServiceLinkedRole` only for the ELB, API Gateway, RDS and EKS services.                                                                                                     |
| Exact state objects       | The state policy covers only the main stack's state object and its lock object. The runner role cannot reach the bootstrap state.                                                      |
| No message access         | The runner manages queue lifecycle only. It cannot send or read messages.                                                                                                              |

## Configuration

### Inputs

| Variable            | Description                                | Validation           |
| ------------------- | ------------------------------------------ | -------------------- |
| `account_id`        | AWS account ID where resources are created | 12 digits            |
| `state_bucket_name` | S3 bucket that holds Terraform state       | Valid S3 bucket name |

### Fixed settings (`locals.tf`)

| Setting                | Value                                                                          |
| ---------------------- | ------------------------------------------------------------------------------ |
| Region                 | `eu-west-2`                                                                    |
| Environment            | `quizx-env-sandbox`                                                            |
| Name prefix            | `quizx`                                                                        |
| Main stack state key   | `projects/quizx-aws-distributed-system/terraform/state/main/terraform.tfstate` |
| Runner role            | `quizx-github-runner-role`                                                     |
| EKS control plane role | `quizx-eks-service-role`                                                       |
| EKS worker node role   | `quizx-eks-nodegroup-service-role`                                             |
| Standard tags          | `Project`, `Environment`, `ManagedBy = terraform`                              |

### Outputs

| Output                 | Description                           |
| ---------------------- | ------------------------------------- |
| `eks_cluster_role_arn` | ARN of the EKS control plane role     |
| `eks_node_role_arn`    | ARN of the EKS worker node role       |
| `ecr_repository_urls`  | Image repository URL for each service |

`infra/terraform` reads both through `terraform_remote_state` when it creates
the cluster and node group.

## Files

The layout follows the [HashiCorp style guide](https://developer.hashicorp.com/terraform/language/style#file-names).

| File                                      | Purpose                                                              |
| ----------------------------------------- | -------------------------------------------------------------------- |
| `terraform.tf`                            | Terraform and provider version constraints, S3 backend.              |
| `providers.tf`                            | AWS provider (account lock, default tags) and GitHub provider notes. |
| `variables.tf`                            | Inputs: account ID and state bucket, both validated.                 |
| `locals.tf`                               | Project settings, naming prefix, state keys, standard tags.          |
| `github.tf`                               | Repository lookups, deployment environment, environment secret.      |
| `iam-roles.tf`                            | OIDC provider and the three IAM roles with their trust policies.     |
| `iam-policies.tf`                         | Managed policies and their attachments.                              |
| `iam-policy-documents.tf`                 | The policy JSON, kept separate for easy review.                      |
| `moved.tf`                                | `moved` blocks that record resource renames in state.                |
| `outputs.tf`                              | EKS role ARNs and repository URLs.                                   |
| `terraform.tfvars.example`                | Template for the git-ignored `terraform.tfvars`.                     |
| `backend.hcl.example`                     | Template for the git-ignored `backend.hcl`.                          |
| `bootstrap-principal-policy.json.example` | Example permissions for the identity that runs bootstrap.            |

## Running it

### Prerequisites

1. An S3 bucket for Terraform state (versioned, encrypted), and the account's
   GitHub OIDC provider (`https://token.actions.githubusercontent.com`, audience
   `sts.amazonaws.com`). Both are created by hand; the runner role refers to
   the provider by ARN.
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
pushes to `main` and `feature/aws-v4` that touch `infra/bootstrap/`, and on
manual dispatch. It runs `terraform init -backend=false`, `fmt -check` and
`validate`. It does not plan or apply.

## Order of operations

**Deploy**

1. Meet the prerequisites above.
2. Apply **this stack**.
3. Apply `infra/terraform`, which runs as the GitHub runner role created here.
   Its `backend.hcl` must use the main stack state key listed above, with
   `use_lockfile = true`, because the state policy grants access to exactly
   that object and its `.tflock`.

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
