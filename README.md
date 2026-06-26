# Terraform AWS Infrastructure with GitHub Actions CI/CD

This repository provisions AWS infrastructure using **Terraform** and automates the full deployment lifecycle — plan, apply, and destroy — using **GitHub Actions**. Changes to `master` automatically trigger a plan, while apply and destroy require a manual trigger with an approval gate.

---

## Table of Contents

- [Overview](#overview)
- [Repository Structure](#repository-structure)
- [Infrastructure](#infrastructure)
  - [AWS VPC](#aws-vpc)
  - [Remote State Backend](#remote-state-backend)
- [CI/CD Pipeline](#cicd-pipeline)
  - [Workflow Triggers](#workflow-triggers)
  - [Jobs](#jobs)
  - [Secrets Required](#secrets-required)
  - [Environment Protection (Approval Gate)](#environment-protection-approval-gate)
- [Prerequisites](#prerequisites)
- [Getting Started](#getting-started)
- [How the Pipeline Works](#how-the-pipeline-works)
- [Security Considerations](#security-considerations)

---

## Overview

This project demonstrates infrastructure-as-code (IaC) on AWS using Terraform, with a GitHub Actions workflow (`test.yml`) that supports three distinct operations:

| Operation   | Trigger                          | Approval Required |
|-------------|----------------------------------|-------------------|
| **Plan**    | Auto on push to `master`         | No                |
| **Apply**   | Manual (`workflow_dispatch`)     | Yes (production)  |
| **Destroy** | Manual (`workflow_dispatch`)     | Yes (production)  |

---

## Repository Structure

```
.
├── .github/
│   └── workflows/
│       └── test.yml          # GitHub Actions CI/CD pipeline
├── backend.tf                # Terraform S3 remote state configuration
├── main.tf                   # AWS resource definitions (VPC)
└── README.md                 # This file
```

---

## Infrastructure

### AWS VPC

Defined in `main.tf`, this provisions a single AWS VPC:

| Property   | Value         |
|------------|---------------|
| Resource   | `aws_vpc`     |
| CIDR Block | `10.0.0.0/24` |
| Tag (name) | `my-vpc`      |

```hcl
resource "aws_vpc" "name" {
    cidr_block = "10.0.0.0/24"
    tags = {
        name = "my-vpc"
    }
}
```

### Remote State Backend

Defined in `backend.tf`, Terraform state is stored remotely in S3 with server-side encryption:

| Property     | Value                                               |
|--------------|-----------------------------------------------------|
| Backend Type | S3                                                  |
| Bucket       | `vijay-terraform-state-bucket-for-all-environments` |
| State Key    | `prod/terraform.tfstate`                            |
| Region       | `us-east-1`                                         |
| Encryption   | Enabled (`encrypt = true`)                          |

```hcl
terraform {
  backend "s3" {
    bucket         = "vijay-terraform-state-bucket-for-all-environments"
    key            = "prod/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
  }
}
```

> **Note:** The S3 bucket must already exist in your AWS account before running `terraform init`.

---

## CI/CD Pipeline

Defined in `.github/workflows/test.yml` — Pipeline name: **Terraform Pipeline**.

### Workflow Triggers

#### 1. Push to `master`
Automatically runs the **plan** job on every push or merge to the `master` branch.

#### 2. `workflow_dispatch` (Manual Trigger)
Allows manual execution from the GitHub Actions UI with a required input:

| Input    | Description              | Default   | Options           |
|----------|--------------------------|-----------|-------------------|
| `action` | Operation to perform     | `apply`   | `apply`, `destroy` |

---

### Jobs

The pipeline has three independent jobs, each conditionally executed based on the trigger:

---

#### Job 1: `plan`
**Runs when:** push to `master` (`github.event_name == 'push'`)
**Runs on:** `ubuntu-latest`

| Step              | Description                                        |
|-------------------|----------------------------------------------------|
| Checkout          | Checks out the repository using `actions/checkout@v4` |
| Setup Terraform   | Installs Terraform CLI via `hashicorp/setup-terraform@v3` |
| Terraform Init    | Initializes providers and configures the S3 backend |
| Terraform Plan    | Generates and displays the execution plan          |

```yaml
- name: Terraform Init
  run: terraform init

- name: Terraform Plan
  run: terraform plan
```

---

#### Job 2: `apply`
**Runs when:** manual trigger with `action = apply`
**Runs on:** `ubuntu-latest`
**Requires:** `production` environment approval

| Step            | Description                                        |
|-----------------|----------------------------------------------------|
| Checkout        | Checks out the repository                          |
| Setup Terraform | Installs Terraform CLI                             |
| Terraform Init  | Initializes and configures the S3 backend          |
| Terraform Apply | Applies changes with `-auto-approve`               |

```yaml
- name: Terraform Apply
  run: terraform apply -auto-approve
```

---

#### Job 3: `destroy`
**Runs when:** manual trigger with `action = destroy`
**Runs on:** `ubuntu-latest`
**Requires:** `production` environment approval

| Step             | Description                                       |
|------------------|---------------------------------------------------|
| Checkout         | Checks out the repository                         |
| Setup Terraform  | Installs Terraform CLI                            |
| Terraform Init   | Initializes and configures the S3 backend         |
| Terraform Destroy| Destroys all managed resources with `-auto-approve` |

```yaml
- name: Terraform Destroy
  run: terraform destroy -auto-approve
```

> ⚠️ **Warning:** The `destroy` job will permanently delete all Terraform-managed AWS resources. Use with caution.

---

### Secrets Required

Configure the following secrets under **Settings → Secrets and variables → Actions** in your GitHub repository:

| Secret Name              | Description                     |
|--------------------------|---------------------------------|
| `AWS_ACCESS_KEY_ID`      | AWS IAM user access key ID      |
| `AWS_SECRET_ACCESS_KEY`  | AWS IAM user secret access key  |

`AWS_DEFAULT_REGION` is hardcoded to `us-east-1` across all jobs.

---

### Environment Protection (Approval Gate)

Both `apply` and `destroy` jobs reference the **`production`** GitHub Environment. This enforces a manual approval gate before either operation can run.

To configure it:
1. Go to your repository → **Settings → Environments**
2. Create (or edit) an environment named `production`
3. Enable **Required reviewers** and assign appropriate users or teams
4. Optionally set a **wait timer** for additional safety before apply/destroy

---

## Prerequisites

- **AWS Account** with permissions to create/manage VPCs
- **S3 Bucket** pre-created for Terraform remote state (`vijay-terraform-state-bucket-for-all-environments` in `us-east-1`)
- **GitHub repository** with Actions enabled
- **AWS IAM credentials** stored as GitHub Secrets (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`)
- **GitHub Environment** named `production` with required reviewers configured

---

## Getting Started

### 1. Clone the Repository

```bash
git clone https://github.com/bhasker9429/Githubactions.git
cd Githubactions
```

### 2. Configure GitHub Secrets

In your GitHub repository, add:
- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`

### 3. Set Up the Production Environment

Create a `production` environment with required reviewers in **Settings → Environments**.

### 4. Trigger a Plan (automatic)

Push any change to the `master` branch — the `plan` job runs automatically:

```bash
git add .
git commit -m "Update infrastructure"
git push origin master
```

### 5. Trigger Apply or Destroy (manual)

1. Go to **Actions** tab → select **Terraform Pipeline**
2. Click **Run workflow**
3. Select `apply` or `destroy` from the dropdown
4. Click **Run workflow**
5. Approve the run in the `production` environment gate

---

## How the Pipeline Works

```
┌──────────────────────────────────────────────────────────┐
│                    TRIGGER TYPES                         │
└─────────────┬──────────────────────────┬─────────────────┘
              │                          │
         push to master         workflow_dispatch
              │                    (manual input)
              ▼                          │
    ┌──────────────────┐        ┌────────┴────────┐
    │   job: plan      │        │  action input?  │
    │                  │        └────────┬────────┘
    │  - tf init       │           apply │  destroy
    │  - tf plan       │                 │
    └──────────────────┘        ┌────────┴────────┐
                                │                 │
                     ┌──────────▼──────┐ ┌────────▼────────┐
                     │   job: apply    │ │  job: destroy   │
                     │  [prod approval]│ │ [prod approval] │
                     │                 │ │                 │
                     │  - tf init      │ │  - tf init      │
                     │  - tf apply     │ │  - tf destroy   │
                     └─────────────────┘ └─────────────────┘
```

---

## Security Considerations

- **State encryption**: Terraform state stored in S3 is encrypted at rest (`encrypt = true`)
- **No credentials in code**: AWS credentials are injected exclusively via GitHub Secrets
- **Dual approval gate**: Both `apply` and `destroy` require reviewer approval via the `production` environment
- **Conditional job execution**: Jobs run only when their specific condition is met — no accidental cross-triggers
- **Destroy protection**: The destroy operation requires an explicit manual input value of `destroy` plus environment approval, reducing accidental teardown risk
- **Least privilege IAM**: The IAM user should have only the permissions required to manage the resources defined in this project

---

> Maintained by **Vijay** | Multi-cloud Infrastructure  
> Remote: https://github.com/bhasker9429/Githubactions.git
