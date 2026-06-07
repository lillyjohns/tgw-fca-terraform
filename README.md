# AWS Transit Gateway Hub-and-Spoke with Inspection VPC + Flexible Cost Allocation (FCA)

This project deploys a multi-account AWS Transit Gateway architecture with centralized traffic inspection using AWS Network Firewall, and demonstrates **Flexible Cost Allocation (FCA)** for granular TGW data processing cost attribution.

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                        Network Account (813180854139)                            │
│                                                                                 │
│  ┌─────────────────────── Inspection VPC (100.64.0.0/24) ─────────────────────┐ │
│  │                                                                             │ │
│  │   ┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐            │ │
│  │   │  Public  │    │   NFW    │    │   TGW    │    │  Public  │            │ │
│  │   │ Subnet   │    │ Endpoint │    │ Subnet   │    │ Subnet   │            │ │
│  │   │  (AZ-a)  │    │  (AZ-a)  │    │  (AZ-a)  │    │  (AZ-b)  │            │ │
│  │   └────┬─────┘    └────┬─────┘    └────┬─────┘    └──────────┘            │ │
│  │        │                │                │                                  │ │
│  │   ┌────┴─────┐         │                │                                  │ │
│  │   │   NAT    │         │                │                                  │ │
│  │   │ Gateway  │◄────────┘                │                                  │ │
│  │   └────┬─────┘                          │                                  │ │
│  │        │                                │                                  │ │
│  │   ┌────┴─────┐                          │                                  │ │
│  │   │   IGW    │                          │                                  │ │
│  │   └────┬─────┘                          │                                  │ │
│  └────────┼────────────────────────────────┼──────────────────────────────────┘ │
│           │                                │                                    │
│           ▼                                │                                    │
│       Internet                             │                                    │
│                                            │                                    │
│  ┌─────────────────────────────────────────┼──────────────────────────────────┐ │
│  │              AWS Transit Gateway         │                                  │ │
│  │                                         │                                  │ │
│  │   ┌─────────────────┐    ┌─────────────┴───────────┐                      │ │
│  │   │ Spoke Route Tbl │    │ Inspection Route Tbl    │                      │ │
│  │   │ 0.0.0.0/0→Insp  │    │ Propagated spoke CIDRs │                      │ │
│  │   └───────┬─────────┘    └─────────────────────────┘                      │ │
│  │           │                                                                │ │
│  │   ┌───────┼────────────────────┐                                          │ │
│  │   │       │                    │                                          │ │
│  └───┼───────┼────────────────────┼──────────────────────────────────────────┘ │
│      │       │                    │                                            │
│  ┌───┼───────┼───────┐    ┌──────┼────────────┐                               │
│  │   │       │       │    │      │            │                               │
│  │   ▼  FCA: Middlebox    │  FCA: Receiver-pay│                               │
│  │  (Transparent)    │    │  (East-West)      │                               │
│  └───────────────────┘    └───────────────────┘                               │
│                                                                                 │
│  ┌──── FCA Metering Policy ────────────────────────────────────────────────────┐│
│  │ • Inspection VPC = Middlebox (transparent to billing)                       ││
│  │ • Rule 100: East-west VPC traffic → Destination pays                        ││
│  │ • Default: Source attachment owner pays (sender-pay)                         ││
│  └─────────────────────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────────────────────┘

┌──────────────────────────┐         ┌──────────────────────────┐
│   Prod Account           │         │   Dev Account            │
│   (028857427225)         │         │   (084027048933)         │
│                          │         │                          │
│  ┌─────────────────────┐ │         │ ┌─────────────────────┐  │
│  │  Prod VPC           │ │         │ │  Dev VPC            │  │
│  │  10.1.0.0/16        │ │         │ │  10.2.0.0/16        │  │
│  │                     │ │         │ │                     │  │
│  │  ┌───────────────┐  │ │         │ │ ┌───────────────┐   │  │
│  │  │ Workload      │  │ │         │ │ │ Workload      │   │  │
│  │  │ EC2 (SSM)     │  │ │         │ │ │ EC2 (SSM)     │   │  │
│  │  │ 0.0.0.0/0→TGW │  │ │         │ │ │ 0.0.0.0/0→TGW│   │  │
│  │  └───────────────┘  │ │         │ │ └───────────────┘   │  │
│  └─────────────────────┘ │         │ └─────────────────────┘  │
└──────────────────────────┘         └──────────────────────────┘
```

## Traffic Flows

### North-South (Internet Egress)
```
EC2 (Spoke) → TGW → Inspection VPC (TGW subnet) → NFW Endpoint → NAT Gateway → IGW → Internet
Return: IGW → NAT → NFW → TGW subnet → TGW → Spoke VPC
```

### East-West (VPC to VPC)
```
EC2 (Prod) → TGW → Inspection VPC → NFW → TGW → Dev VPC
```

### FCA Cost Attribution
- **Inspection VPC** is marked as a **middlebox** — its attachment is invisible to billing
- **East-west traffic**: Destination account pays (receiver-pay model)
- **All other traffic**: Source account pays (default sender-pay)

## Prerequisites

- Terraform >= 1.5.0
- AWS CLI v2
- 3 AWS accounts in the same AWS Organization
- `OrganizationAccountAccessRole` in spoke accounts (standard for AWS Organizations)
- Credentials that can assume the role in all 3 accounts

## Deployment

### Step 1: Network Account (TGW + Inspection VPC + FCA)

```bash
cd network-account
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values

terraform init
terraform plan
terraform apply
```

Note the outputs — you'll need `spoke_route_table_id` and `inspection_route_table_id`.

### Step 2: Spoke Accounts (Prod + Dev VPCs)

```bash
cd spoke-accounts
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — paste route table IDs from Step 1

terraform init
terraform plan
terraform apply
```

### Step 3: Verify

1. **SSM into instances:**
   ```bash
   # Prod instance
   aws ssm start-session --target <prod-instance-id> \
     --region us-east-2 \
     --profile prod

   # Test internet egress
   curl -I https://www.amazon.com
   ping 10.2.1.1  # east-west to dev
   ```

2. **Check FCA policy:**
   ```bash
   aws ec2 describe-transit-gateway-metering-policies \
     --region us-east-2
   ```

3. **Monitor costs in Cost Explorer** (takes ~24h to reflect)

## FCA Configuration Details

| Rule | Match | Metered Account | Use Case |
|------|-------|-----------------|----------|
| Middlebox | Inspection VPC attachment | Transparent | Security inspection costs bypass |
| 100 | VPC → VPC (east-west) | Destination owner | Receiver-pay for cross-account |
| Default | All other traffic | Source owner | Standard sender-pay |

### Why FCA Matters

Without FCA, the Network account (TGW owner) or inspection account absorbs all data processing costs. With FCA:
- **Security teams** don't bear costs for traffic they inspect on behalf of others
- **Application teams** see the true networking cost of their workloads
- **Finance** gets accurate chargeback without manual log analysis

## Cleanup

```bash
# Reverse order
cd spoke-accounts && terraform destroy
cd network-account && terraform destroy
```

## References

- [FCA Blog Post](https://aws.amazon.com/blogs/networking-and-content-delivery/introducing-flexible-cost-allocation-for-aws-transit-gateway/)
- [Hub-and-Spoke Reference](https://github.com/aws-samples/hub-and-spoke-with-inspection-vpc-terraform)
- [TGW Pricing](https://aws.amazon.com/transit-gateway/pricing/)
- [AWS Network Firewall](https://aws.amazon.com/network-firewall/)

## License

MIT
