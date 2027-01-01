# ==============================================================================
# IAM policy documents
# ==============================================================================
# The policy JSON, written as HCL objects. iam-policies.tf wraps each one in a
# managed policy. Keeping the documents apart from the resources makes the
# permissions easy to review on their own.
#
# Least-privilege techniques used throughout:
#
#   Region lock   aws:RequestedRegion / ec2:Region equals the deployment region
#   Name scope    resource ARNs limited to "<name_prefix>-*"
#   Tag scope     aws:RequestTag / aws:ResourceTag must carry the project's
#                 Project, Environment and ManagedBy tags
#   PassRole      only the two bootstrap EKS roles, only to EKS or EC2
#
# Describe/List calls that IAM cannot scope to a resource use Resource "*",
# locked to the region where the condition key allows it.
# ==============================================================================
locals {
  # ----------------------------------------------------------------------------
  # GitHub runner role: Terraform state
  # ----------------------------------------------------------------------------
  # List and read/write the bootstrap and main state objects, and manage their
  # S3-native lock files.
  # ----------------------------------------------------------------------------
  github_runner_terraform_state_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ListStatePath"
        Action   = "s3:ListBucket"
        Effect   = "Allow"
        Resource = "arn:aws:s3:::${local.project.state_bucket_name}"
        Condition = {
          StringEquals = {
            "s3:prefix" = [
              "${local.project.main_state_key}",
              "${local.project.main_state_lock_key}"
            ]
          }
        }
      },

      {
        Sid = "ReadWriteTerraformState"
        Action = [
          "s3:GetObject",
          "s3:PutObject"
        ]
        Effect = "Allow"
        Resource = [
          "arn:aws:s3:::${local.project.state_bucket_name}",
          "arn:aws:s3:::${local.project.state_bucket_name}/${local.project.main_state_key}",
          "arn:aws:s3:::${local.project.state_bucket_name}/${local.project.main_state_lock_key}"
        ]
      },

      # Releasing the S3-native lock deletes the lock object. The state object
      # itself cannot be deleted.
      {
        Sid      = "ReleaseTerraformStateLock"
        Action   = "s3:DeleteObject"
        Effect   = "Allow"
        Resource = "arn:aws:s3:::${local.project.state_bucket_name}/${local.project.main_state_lock_key}"
      },
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: STS
  # ----------------------------------------------------------------------------
  # Permission to assume the GitHub runner role.
  # ----------------------------------------------------------------------------
  github_runner_sts_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AssumeTerraformExecutionRole"
        Action   = "sts:AssumeRole"
        Effect   = "Allow"
        Resource = aws_iam_role.github_runner.arn
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: deployment checks
  # ----------------------------------------------------------------------------
  # Used during application deployment: wait for the project's ACM certificate,
  # find security groups, and open/close temporary SSH rules on the project's
  # tagged security groups.
  # ----------------------------------------------------------------------------
  github_runner_deployment_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "WaitForManagedCertificate"
        Action   = "acm:DescribeCertificate"
        Effect   = "Allow"
        Resource = "arn:aws:acm:${local.project.region}:${local.project.account_id}:certificate/*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/Project"     = local.project.name
            "aws:ResourceTag/Environment" = local.project.environment
            "aws:ResourceTag/ManagedBy"   = local.project.managedby
          }
        }
      },
      {
        Sid      = "DiscoverSecurityGroupsForDeployment"
        Action   = "ec2:DescribeSecurityGroups"
        Effect   = "Allow"
        Resource = "*"
        Condition = {
          StringEquals = {
            "ec2:Region" = local.project.region
          }
        }
      },
      {
        Sid = "ManageTemporaryDeploymentSshRules"
        Action = [
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupIngress"
        ]
        Effect   = "Allow"
        Resource = "arn:aws:ec2:${local.project.region}:${local.project.account_id}:security-group/*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/Project"     = local.project.name
            "aws:ResourceTag/Environment" = local.project.environment
            "aws:ResourceTag/ManagedBy"   = local.project.managedby
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: EC2 and VPC networking
  # ----------------------------------------------------------------------------
  # Describe calls cannot be resource-scoped in IAM, so they are allowed on
  # "*". All mutating calls are locked to the deployment region.
  # ----------------------------------------------------------------------------
  github_runner_ec2_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEc2ReadOnlyDiscovery"
        Effect = "Allow"
        Action = [
          "ec2:DescribeAvailabilityZones",
          "ec2:DescribeImages",
          "ec2:DescribeInstances",
          "ec2:DescribeInstanceAttribute",
          "ec2:DescribeInstanceCreditSpecifications",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeInstanceStatus",
          "ec2:DescribeInternetGateways",
          "ec2:DescribeKeyPairs",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeRouteTables",
          "ec2:DescribeSecurityGroupRules",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeSubnets",
          "ec2:DescribeTags",
          "ec2:DescribeVpcAttribute",
          "ec2:DescribeVolumes",
          "ec2:DescribeVpcs"
        ]
        Resource = "*"
      },
      {
        Sid    = "AllowEc2ProvisioningInDeploymentRegion"
        Effect = "Allow"
        Action = [
          "ec2:RunInstances",
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:TerminateInstances",
          "ec2:ModifyInstanceAttribute",
          "ec2:CreateVpc",
          "ec2:DeleteVpc",
          "ec2:ModifyVpcAttribute",
          "ec2:CreateSubnet",
          "ec2:DeleteSubnet",
          "ec2:ModifySubnetAttribute",
          "ec2:CreateInternetGateway",
          "ec2:DeleteInternetGateway",
          "ec2:AttachInternetGateway",
          "ec2:DetachInternetGateway",
          "ec2:CreateRouteTable",
          "ec2:DeleteRouteTable",
          "ec2:CreateRoute",
          "ec2:DeleteRoute",
          "ec2:ReplaceRoute",
          "ec2:ReplaceRouteTableAssociation",
          "ec2:AssociateRouteTable",
          "ec2:DisassociateRouteTable",
          "ec2:CreateSecurityGroup",
          "ec2:DeleteSecurityGroup",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:ModifySecurityGroupRules",
          "ec2:ImportKeyPair",
          "ec2:DeleteKeyPair",
          "ec2:CreateTags",
          "ec2:DeleteTags"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "ec2:Region" = local.project.region
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: Elastic Load Balancing (ALB)
  # ----------------------------------------------------------------------------
  github_runner_elbv2_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowElbv2ProvisioningInDeploymentRegion"
        Effect = "Allow"
        Action = [
          "elasticloadbalancing:CreateLoadBalancer",
          "elasticloadbalancing:DeleteLoadBalancer",
          "elasticloadbalancing:DescribeLoadBalancerAttributes",
          "elasticloadbalancing:DescribeLoadBalancers",
          "elasticloadbalancing:ModifyLoadBalancerAttributes",
          "elasticloadbalancing:SetSubnets",
          "elasticloadbalancing:SetSecurityGroups",
          "elasticloadbalancing:CreateTargetGroup",
          "elasticloadbalancing:DeleteTargetGroup",
          "elasticloadbalancing:DescribeTargetGroupAttributes",
          "elasticloadbalancing:DescribeTargetGroups",
          "elasticloadbalancing:ModifyTargetGroup",
          "elasticloadbalancing:ModifyTargetGroupAttributes",
          "elasticloadbalancing:CreateListener",
          "elasticloadbalancing:DeleteListener",
          "elasticloadbalancing:DescribeListenerAttributes",
          "elasticloadbalancing:DescribeListeners",
          "elasticloadbalancing:ModifyListener",
          "elasticloadbalancing:ModifyListenerAttributes",
          "elasticloadbalancing:CreateRule",
          "elasticloadbalancing:DeleteRule",
          "elasticloadbalancing:DescribeRules",
          "elasticloadbalancing:ModifyRule",
          "elasticloadbalancing:RegisterTargets",
          "elasticloadbalancing:DeregisterTargets",
          "elasticloadbalancing:DescribeTargetHealth",
          "elasticloadbalancing:AddTags",
          "elasticloadbalancing:RemoveTags",
          "elasticloadbalancing:DescribeTags"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = local.project.region
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: API Gateway
  # ----------------------------------------------------------------------------
  # API Gateway authorises by HTTP verb on resource paths, so access is granted
  # per verb and locked to the deployment region.
  # ----------------------------------------------------------------------------
  github_runner_apigateway_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowApiGatewayProvisioningInDeploymentRegion"
        Effect = "Allow"
        Action = [
          "apigateway:GET",
          "apigateway:POST",
          "apigateway:PUT",
          "apigateway:PATCH",
          "apigateway:DELETE",
          "apigateway:TagResource",
          "apigateway:UntagResource"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = local.project.region
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: ECR image push
  # ----------------------------------------------------------------------------
  # Push to the service repositories only. The repositories themselves are
  # managed here in bootstrap, so the runner cannot create or delete them.
  # ----------------------------------------------------------------------------
  github_runner_ecr_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        # Registry-wide login. AWS does not allow a resource ARN for it.
        Sid      = "GetEcrAuthorizationToken"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Sid    = "PushServiceImages"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage"
        ]
        Resource = [for repo in aws_ecr_repository.service : repo.arn]
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: KMS keys
  # ----------------------------------------------------------------------------
  # Key IDs are random, so access is scoped by tag: new keys must carry the
  # project tags, and only keys that carry them can be managed.
  # ----------------------------------------------------------------------------
  github_runner_kms_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CreateTaggedProjectKeys"
        Effect = "Allow"
        Action = [
          "kms:CreateKey",
          "kms:TagResource"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestTag/Project"     = local.project.name
            "aws:RequestTag/Environment" = local.project.environment
            "aws:RequestTag/ManagedBy"   = local.project.managedby
          }
        }
      },
      {
        # CreateGrant lets EKS use the key to encrypt Kubernetes Secrets.
        Sid    = "ManageTaggedProjectKeys"
        Effect = "Allow"
        Action = [
          "kms:DescribeKey",
          "kms:GetKeyPolicy",
          "kms:GetKeyRotationStatus",
          "kms:EnableKeyRotation",
          "kms:DisableKeyRotation",
          "kms:UpdateKeyDescription",
          "kms:ListResourceTags",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:CreateGrant",
          "kms:ScheduleKeyDeletion",
          "kms:CancelKeyDeletion"
        ]
        Resource = "arn:aws:kms:${local.project.region}:${local.project.account_id}:key/*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/Project"     = local.project.name
            "aws:ResourceTag/Environment" = local.project.environment
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: Secrets Manager
  # ----------------------------------------------------------------------------
  # Limited to secrets named "<name_prefix>-*". GetSecretValue is needed because
  # Terraform reads a secret version back when it refreshes state.
  # ----------------------------------------------------------------------------
  github_runner_secretsmanager_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageProjectSecrets"
        Effect = "Allow"
        Action = [
          "secretsmanager:CreateSecret",
          "secretsmanager:UpdateSecret",
          "secretsmanager:DeleteSecret",
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetResourcePolicy",
          "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue",
          "secretsmanager:ListSecretVersionIds",
          "secretsmanager:UpdateSecretVersionStage",
          "secretsmanager:TagResource",
          "secretsmanager:UntagResource"
        ]
        Resource = "arn:aws:secretsmanager:${local.project.region}:${local.project.account_id}:secret:${local.name_prefix}-*"
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: S3 project buckets
  # ----------------------------------------------------------------------------
  # Bucket configuration only, for buckets named "<name_prefix>-*". No object
  # access. The state bucket has its own policy.
  # ----------------------------------------------------------------------------
  github_runner_s3_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageProjectBuckets"
        Effect = "Allow"
        Action = [
          "s3:CreateBucket",
          "s3:DeleteBucket",
          "s3:ListBucket",
          "s3:GetBucket*",
          "s3:GetAccelerateConfiguration",
          "s3:GetEncryptionConfiguration",
          "s3:GetLifecycleConfiguration",
          "s3:GetReplicationConfiguration",
          "s3:PutBucketTagging",
          "s3:PutBucketPublicAccessBlock",
          "s3:ListTagsForResource",
          "s3:TagResource",
          "s3:UntagResource"
        ]
        Resource = "arn:aws:s3:::${local.name_prefix}-*"
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: ACM certificates
  # ----------------------------------------------------------------------------
  # New certificates must be requested with the project tags, and existing ones
  # can only be managed if they carry those tags.
  # ----------------------------------------------------------------------------
  github_runner_acm_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "RequestTaggedCertificates"
        Effect = "Allow"
        Action = [
          "acm:RequestCertificate",
          "acm:AddTagsToCertificate"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestTag/Project"     = local.project.name
            "aws:RequestTag/Environment" = local.project.environment
            "aws:RequestTag/ManagedBy"   = local.project.managedby
            "aws:RequestedRegion"        = local.project.region
          }
        }
      },
      {
        Sid    = "ManageTaggedCertificates"
        Effect = "Allow"
        Action = [
          "acm:DescribeCertificate",
          "acm:DeleteCertificate",
          "acm:AddTagsToCertificate",
          "acm:RemoveTagsFromCertificate",
          "acm:ListTagsForCertificate"
        ]
        Resource = "arn:aws:acm:${local.project.region}:${local.project.account_id}:certificate/*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/Project"     = local.project.name
            "aws:ResourceTag/Environment" = local.project.environment
            "aws:ResourceTag/ManagedBy"   = local.project.managedby
          }
        }
      },
      {
        Sid      = "ListCertificatesInDeploymentRegion"
        Effect   = "Allow"
        Action   = "acm:ListCertificates"
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = local.project.region
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: service-linked roles for ELB and API Gateway
  # ----------------------------------------------------------------------------
  # AWS creates these roles the first time each service is used in an account.
  # The statement allows only these two exact roles.
  # ----------------------------------------------------------------------------
  github_runner_service_linked_roles_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CreateRequiredServiceLinkedRoles"
        Effect = "Allow"
        Action = "iam:CreateServiceLinkedRole"
        Resource = [
          "arn:aws:iam::${local.project.account_id}:role/aws-service-role/elasticloadbalancing.amazonaws.com/AWSServiceRoleForElasticLoadBalancing",
          "arn:aws:iam::${local.project.account_id}:role/aws-service-role/ops.apigateway.amazonaws.com/AWSServiceRoleForAPIGateway"
        ]
        Condition = {
          StringEquals = {
            "iam:AWSServiceName" = [
              "elasticloadbalancing.amazonaws.com",
              "ops.apigateway.amazonaws.com"
            ]
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: SQS queues
  # ----------------------------------------------------------------------------
  # Queue lifecycle only (create, configure, delete), never message access.
  # Creation requires the project tags.
  # ----------------------------------------------------------------------------
  github_runner_sqs_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "CreateTaggedProjectQueues"
        Effect = "Allow"
        Action = [
          "sqs:CreateQueue",
          "sqs:TagQueue"
        ]
        Resource = "arn:aws:sqs:${local.project.region}:${local.project.account_id}:${local.name_prefix}-*"
        Condition = {
          StringEquals = {
            "aws:RequestTag/Project"     = local.project.name
            "aws:RequestTag/Environment" = local.project.environment
            "aws:RequestTag/ManagedBy"   = local.project.managedby
          }
        }
      },
      {
        Sid    = "ManageTaggedProjectQueues"
        Effect = "Allow"
        Action = [
          "sqs:DeleteQueue",
          "sqs:GetQueueAttributes",
          "sqs:ListQueueTags",
          "sqs:SetQueueAttributes",
          "sqs:TagQueue",
          "sqs:UntagQueue"
        ]
        Resource = "arn:aws:sqs:${local.project.region}:${local.project.account_id}:${local.name_prefix}-*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = local.project.region
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: RDS service-linked role
  # ----------------------------------------------------------------------------
  github_runner_rds_service_linked_role_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "CreateRdsServiceLinkedRole"
        Effect   = "Allow"
        Action   = "iam:CreateServiceLinkedRole"
        Resource = "arn:aws:iam::${local.project.account_id}:role/aws-service-role/rds.amazonaws.com/AWSServiceRoleForRDS"
        Condition = {
          StringEquals = {
            "iam:AWSServiceName" = "rds.amazonaws.com"
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: VPC endpoints
  # ----------------------------------------------------------------------------
  # Endpoint lifecycle plus the describe calls it depends on. Locked to the
  # deployment region.
  # ----------------------------------------------------------------------------
  github_runner_vpc_endpoint_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageVpcEndpoints"
        Effect = "Allow"
        Action = [
          "ec2:CreateVpcEndpoint",
          "ec2:ModifyVpcEndpoint",
          "ec2:DeleteVpcEndpoints",
          "ec2:DescribeVpcEndpoints",
          "ec2:DescribeVpcEndpointServices",
          "ec2:DescribeVpcs",
          "ec2:DescribeSubnets",
          "ec2:DescribeRouteTables",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribePrefixLists",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeTags",
          "ec2:CreateTags",
          "ec2:DeleteTags"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "ec2:Region" = local.project.region
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: RDS
  # ----------------------------------------------------------------------------
  # DB instances, subnet groups, and snapshots in this account and region.
  # ----------------------------------------------------------------------------
  github_runner_rds_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DescribeRDSResources"
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:DescribeDBSubnetGroups",
          "rds:DescribeDBSnapshots",
          "rds:DescribeDBEngineVersions",
          "rds:DescribeOrderableDBInstanceOptions",
          "rds:DescribePendingMaintenanceActions",
          "rds:ListTagsForResource"
        ]
        Resource = "arn:aws:rds:${local.project.region}:${local.project.account_id}:*"
      },
      {
        Sid    = "ManageRDSResources"
        Effect = "Allow"
        Action = [
          "rds:CreateDBInstance",
          "rds:ModifyDBInstance",
          "rds:DeleteDBInstance",
          "rds:RebootDBInstance",
          "rds:CreateDBSubnetGroup",
          "rds:ModifyDBSubnetGroup",
          "rds:DeleteDBSubnetGroup",
          "rds:CreateDBSnapshot",
          "rds:DeleteDBSnapshot",
          "rds:RestoreDBInstanceFromDBSnapshot",
          "rds:AddTagsToResource",
          "rds:RemoveTagsFromResource"
        ]
        Resource = "arn:aws:rds:${local.project.region}:${local.project.account_id}:*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = local.project.region
          }
        }
      }
    ]
  }

  # ----------------------------------------------------------------------------
  # GitHub runner role: EKS
  # ----------------------------------------------------------------------------
  # Cluster and node group management for "<name_prefix>-*". The
  # role may pass only the two bootstrap EKS roles, and only to EKS or EC2,
  # which blocks privilege escalation through iam:PassRole.
  # ----------------------------------------------------------------------------
  github_runner_eks_policy_document = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageEKSCluster"
        Effect = "Allow"
        Action = [
          "eks:CreateCluster",
          "eks:DescribeCluster",
          "eks:UpdateClusterConfig",
          "eks:UpdateClusterVersion",
          "eks:DeleteCluster",
          "eks:TagResource",
          "eks:UntagResource",
          "eks:ListTagsForResource"
        ]
        Resource = "arn:aws:eks:${local.project.region}:${local.project.account_id}:cluster/${local.name_prefix}-*"
      },
      {
        Sid    = "ManageEKSNodeGroups"
        Effect = "Allow"
        Action = [
          "eks:CreateNodegroup",
          "eks:DescribeNodegroup",
          "eks:UpdateNodegroupConfig",
          "eks:UpdateNodegroupVersion",
          "eks:DeleteNodegroup",
          "eks:TagResource",
          "eks:UntagResource",
          "eks:ListTagsForResource"
        ]
        Resource = [
          "arn:aws:eks:${local.project.region}:${local.project.account_id}:cluster/${local.name_prefix}-*",
          "arn:aws:eks:${local.project.region}:${local.project.account_id}:nodegroup/${local.name_prefix}-*"
        ]
      },
      {
        Sid    = "ReadEKS"
        Effect = "Allow"
        Action = [
          "eks:ListNodegroups",
          "eks:DescribeUpdate",
          "eks:ListUpdates"
        ]
        Resource = "arn:aws:eks:${local.project.region}:${local.project.account_id}:*"
      },
      {
        # eks:ListClusters has no resource-level permissions, so IAM only
        # matches it against Resource "*". It is region-locked instead.
        Sid      = "ListEKSClusters"
        Effect   = "Allow"
        Action   = "eks:ListClusters"
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = local.project.region
          }
        }
      },
      {
        Sid    = "ReadEKSRequiredRoles"
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:ListAttachedRolePolicies"
        ]
        Resource = [
          aws_iam_role.eks_service.arn,
          aws_iam_role.eks_node_group_service.arn,
          "arn:aws:iam::${local.project.account_id}:role/aws-service-role/eks.amazonaws.com/*",
          "arn:aws:iam::${local.project.account_id}:role/aws-service-role/eks-nodegroup.amazonaws.com/*"
        ]
      },
      {
        Sid      = "CreateEKSServiceLinkedRoles"
        Effect   = "Allow"
        Action   = "iam:CreateServiceLinkedRole"
        Resource = "*"
        Condition = {
          StringEquals = {
            "iam:AWSServiceName" = [
              "eks.amazonaws.com",
              "eks-nodegroup.amazonaws.com"
            ]
          }
        }
      },
      {
        Sid    = "PassEKSServiceRoles"
        Effect = "Allow"
        Action = "iam:PassRole"
        Resource = [
          aws_iam_role.eks_service.arn,
          aws_iam_role.eks_node_group_service.arn
        ]
        Condition = {
          StringEquals = {
            "iam:PassedToService" = [
              "eks.amazonaws.com",
              "ec2.amazonaws.com"
            ]
          }
        }
      }
    ]
  }
}
