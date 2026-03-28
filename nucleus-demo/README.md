# DXC Nucleus — AWS Demo Environment

Full-stack AWS demo environment for the DXC Nucleus platform, provisioned with Terraform and deployed on EKS.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         AWS Account (eu-west-1)                         │
│                                                                         │
│  ┌─────────────────── VPC: 10.0.0.0/16 ──────────────────────────────┐ │
│  │                                                                     │ │
│  │  Public Subnets (3 AZs)   Private Subnets (3 AZs)   DB Subnets    │ │
│  │  ┌─────────────────┐      ┌──────────────────────┐  ┌──────────┐  │ │
│  │  │ Internet Gateway│      │   EKS Node Groups    │  │  Aurora  │  │ │
│  │  │ NAT Gateways    │      │   nucleus-core        │  │ PostgreSQL│  │ │
│  │  │ ALB (WAF)       │      │   nucleus-api         │  └──────────┘  │ │
│  │  └─────────────────┘      │   nucleus-ui          │                │ │
│  │                           │   nucleus-worker      │  ┌──────────┐  │ │
│  │                           │   nucleus-agent       │  │ElastiCache│  │ │
│  │                           └──────────────────────┘  │  Redis   │  │ │
│  │                                                      └──────────┘  │ │
│  └─────────────────────────────────────────────────────────────────────┘ │
│                                                                         │
│  Git / CI-CD                    Observability            Security       │
│  ┌─────────────────────┐        ┌──────────────────┐   ┌────────────┐  │
│  │ CodeCommit (3 repos)│        │ CloudWatch        │   │ GuardDuty  │  │
│  │ CodePipeline        │        │   Dashboards      │   │ SecurityHub│  │
│  │ CodeBuild           │        │   Alarms          │   │ AWS Config │  │
│  │   Build + Scan      │        │   Container Insights│ │ WAF v2     │  │
│  │   Deploy to EKS     │        │ CloudTrail        │   │ KMS        │  │
│  │ ECR (5 repos)       │        │ X-Ray             │   └────────────┘  │
│  └─────────────────────┘        └──────────────────┘                   │
│                                                                         │
│  Data                           Automation                             │
│  ┌─────────────────────┐        ┌──────────────────────────────────┐   │
│  │ DynamoDB            │        │ EventBridge (custom bus)          │   │
│  │   nucleus-events    │───────▶│   Pod failure → Lambda           │   │
│  │   nucleus-audit     │        │   Security finding → Lambda       │   │
│  │   nucleus-sessions  │        │   Nightly report → Lambda         │   │
│  │ S3                  │        │   Hourly health check → Lambda    │   │
│  │   config / logs     │        │ Lambda                            │   │
│  │   reports           │        │   auto-remediation                │   │
│  │ Secrets Manager     │        │   event-processor                 │   │
│  └─────────────────────┘        └──────────────────────────────────┘   │
│                                                                         │
│  Service Mesh                   API                                     │
│  ┌─────────────────────┐        ┌──────────────────┐                   │
│  │ AWS App Mesh        │        │ API Gateway       │                   │
│  │   Virtual Nodes     │        │   REST /v1        │                   │
│  │   Virtual Routers   │        │   Usage Plans     │                   │
│  │   Virtual Services  │        │   IAM Auth        │                   │
│  │ Cloud Map (DNS)     │        │   WAF             │                   │
│  └─────────────────────┘        └──────────────────┘                   │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## AWS Services Used

| Category | Service | Purpose |
|---|---|---|
| **Compute** | Amazon EKS | Nucleus microservices runtime |
| **Container Registry** | Amazon ECR | Docker image storage (5 repos) |
| **Git** | AWS CodeCommit | Source repositories (platform, config, infra) |
| **CI/CD** | AWS CodePipeline | Orchestrate build → scan → approve → deploy |
| | AWS CodeBuild | Build images, run Trivy security scan, deploy to EKS |
| **Networking** | Amazon VPC | Isolated 3-AZ network with public/private/DB tiers |
| | AWS ALB | Internet-facing ingress (via AWS LB Controller) |
| **Database** | Amazon Aurora (PostgreSQL) | Operational data, CMDB, workflows |
| **Cache** | Amazon ElastiCache (Redis) | API caching, session store, pub/sub |
| **NoSQL** | Amazon DynamoDB | Events, audit log, sessions |
| **Storage** | Amazon S3 | Config, logs, reports, pipeline artifacts |
| **Secrets** | AWS Secrets Manager | Service credentials, API keys, Redis auth |
| **Encryption** | AWS KMS | Encrypt all data at rest |
| **Monitoring** | Amazon CloudWatch | Dashboards, alarms, log groups, Container Insights |
| | AWS X-Ray | Distributed tracing |
| | AWS CloudTrail | API audit log |
| **Automation** | Amazon EventBridge | Event-driven rules (pod failures, security findings, schedules) |
| | AWS Lambda | Auto-remediation, event processing, reports |
| | Amazon SQS | Lambda DLQ |
| **Security** | AWS Security Hub | Centralised security findings |
| | Amazon GuardDuty | Threat detection (S3, EKS, EC2) |
| | AWS Config | Compliance rules |
| | AWS WAF v2 | Web application firewall |
| **Service Mesh** | AWS App Mesh | mTLS, retries, traffic routing |
| | AWS Cloud Map | Service discovery |
| **API** | Amazon API Gateway | REST API with request validation, usage plans |
| **IaC State** | S3 + DynamoDB | Terraform remote state with locking |

---

## Repository Structure

```
nucleus-demo/
├── terraform/             # Infrastructure as Code
│   ├── main.tf            # Providers, backend, TF state bootstrap
│   ├── variables.tf       # All input variables
│   ├── locals.tf          # Computed local values
│   ├── outputs.tf         # Key output values
│   ├── vpc.tf             # VPC, subnets, NAT, IGW, flow logs, SGs
│   ├── eks.tf             # EKS cluster, node groups, Helm charts, IRSA
│   ├── ecr.tf             # ECR repositories + lifecycle policies
│   ├── codecommit.tf      # CodeCommit repos + event bridge triggers
│   ├── codebuild.tf       # CodeBuild projects (build / scan / deploy)
│   ├── codepipeline.tf    # CodePipeline + artifact S3 buckets
│   ├── rds.tf             # Aurora PostgreSQL serverless v2
│   ├── dynamodb.tf        # DynamoDB tables (events, audit, sessions)
│   ├── elasticache.tf     # ElastiCache Redis replication group
│   ├── s3.tf              # Application S3 buckets (config, logs, reports)
│   ├── cloudwatch.tf      # Dashboards, alarms, SNS, CloudTrail
│   ├── eventbridge.tf     # EventBridge rules and targets
│   ├── lambda.tf          # Lambda functions + DLQ + log groups
│   ├── secretsmanager.tf  # KMS key + all Secrets Manager secrets
│   ├── iam.tf             # All IAM roles and policies
│   ├── security.tf        # Security Hub, GuardDuty, Config, WAF
│   ├── appmesh.tf         # App Mesh + Cloud Map service discovery
│   ├── apigateway.tf      # API Gateway REST API + usage plans
│   ├── policies/          # IAM policy JSON files
│   └── terraform.tfvars.example
│
├── k8s/                   # Kubernetes manifests
│   ├── namespaces.yaml
│   ├── nucleus-core/      # deployment, service, HPA
│   ├── nucleus-api/       # deployment, service, HPA
│   ├── nucleus-ui/        # deployment, service
│   ├── appmesh/           # virtual nodes, router, services
│   └── ingress.yaml       # ALB Ingress
│
├── buildspec/             # CodeBuild build specifications
│   ├── buildspec-build.yml   # lint → test → docker build → ECR push
│   ├── buildspec-scan.yml    # Trivy CVE scan (pipeline gate)
│   └── buildspec-deploy.yml  # kubectl + Helm deploy to EKS
│
└── lambda/                # Lambda function code
    ├── auto-remediation/
    │   └── index.py       # EKS pod failure + Security Hub remediation
    └── event-processor/
        └── index.py       # DynamoDB streams, S3, API Gateway, schedules
```

---

## Getting Started

### Prerequisites

- AWS CLI ≥ 2.x configured with appropriate permissions
- Terraform ≥ 1.5
- `kubectl` ≥ 1.29
- `helm` ≥ 3.14
- Docker (for local image builds)

### 1. Bootstrap Terraform State

> First-time only — state bucket does not yet exist.

```bash
cd nucleus-demo/terraform

# Comment out the backend "s3" block in main.tf, then:
terraform init
terraform apply -target=aws_s3_bucket.tfstate \
                -target=aws_s3_bucket_versioning.tfstate \
                -target=aws_s3_bucket_server_side_encryption_configuration.tfstate \
                -target=aws_s3_bucket_public_access_block.tfstate \
                -target=aws_dynamodb_table.tfstate_lock

# Uncomment the backend block, update bucket name with your account ID, then:
terraform init -migrate-state
```

### 2. Configure Variables

```bash
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
```

### 3. Deploy Infrastructure

```bash
terraform plan
terraform apply
```

Deployment takes approximately 25–35 minutes (EKS dominates).

### 4. Configure kubectl

```bash
$(terraform output -raw kubeconfig_command)
kubectl get nodes
```

### 5. Apply Kubernetes Manifests

The CI/CD pipeline deploys manifests automatically on push to `main` in CodeCommit. For manual apply:

```bash
kubectl apply -f k8s/namespaces.yaml
kubectl apply -f k8s/appmesh/
kubectl apply -f k8s/nucleus-core/
kubectl apply -f k8s/nucleus-api/
kubectl apply -f k8s/nucleus-ui/
kubectl apply -f k8s/ingress.yaml
```

### 6. Access the Demo

```bash
# Get the ALB DNS name
kubectl get ingress nucleus-ingress -n nucleus \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'

# CloudWatch Dashboard
terraform output cloudwatch_dashboard_url

# API Gateway
terraform output api_gateway_invoke_url
```

---

## CI/CD Pipeline Flow

```
CodeCommit push to main
        │
        ▼
  ┌─────────────┐
  │   Source    │  CodeCommit → nucleus-platform/main
  └──────┬──────┘
         │
         ▼
  ┌─────────────┐
  │    Build    │  lint → unit tests → docker build → ECR push
  └──────┬──────┘
         │
         ▼
  ┌─────────────┐
  │ SecurityScan│  Trivy CVE scan — CRITICAL = pipeline blocked
  └──────┬──────┘
         │
         ▼
  ┌─────────────┐
  │   Approve   │  Manual approval via SNS email notification
  └──────┬──────┘
         │
         ▼
  ┌─────────────┐
  │   Deploy    │  kubectl apply + Helm upgrade → EKS rolling deploy
  └─────────────┘
```

---

## Destroy

```bash
cd nucleus-demo/terraform
terraform destroy
```

> Note: The Terraform state S3 bucket has `prevent_destroy = true`. Remove that lifecycle block before destroying.
