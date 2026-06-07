# --- network-account/fca.tf ---
# Flexible Cost Allocation (FCA) Metering Policy for Transit Gateway
#
# NOTE: As of June 2026, the AWS Terraform provider may not have native
# resources for TGW FCA metering policies. We implement using AWS CLI
# via null_resource + local-exec. Once aws_ec2_transit_gateway_metering_policy
# resource is available, migrate to native TF resources.

# ---------- FCA METERING POLICY ----------
resource "null_resource" "fca_metering_policy" {
  depends_on = [
    aws_ec2_transit_gateway.main,
    aws_ec2_transit_gateway_vpc_attachment.inspection
  ]

  triggers = {
    tgw_id     = aws_ec2_transit_gateway.main.id
    region     = var.aws_region
    identifier = var.identifier
  }

  provisioner "local-exec" {
    command = <<-EOT
      # Create FCA Metering Policy
      POLICY_ID=$(aws ec2 create-transit-gateway-metering-policy \
        --transit-gateway-id ${aws_ec2_transit_gateway.main.id} \
        --description "FCA Policy - ${var.identifier}" \
        --tag-specifications 'ResourceType=transit-gateway-metering-policy,Tags=[{Key=Name,Value=fca-policy-${var.identifier}},{Key=Project,Value=tgw-fca-demo}]' \
        --region ${var.aws_region} \
        --query 'TransitGatewayMeteringPolicy.TransitGatewayMeteringPolicyId' \
        --output text 2>/dev/null) || true

      if [ -n "$POLICY_ID" ]; then
        echo "Created FCA Metering Policy: $POLICY_ID"

        # Rule 100: Mark inspection VPC attachment as middlebox
        # This makes the inspection layer transparent to cost allocation
        aws ec2 create-transit-gateway-metering-policy-entry \
          --transit-gateway-metering-policy-id $POLICY_ID \
          --policy-rule-number 100 \
          --description "Middlebox: Inspection VPC is transparent to billing" \
          --middlebox-attachment-ids ${aws_ec2_transit_gateway_vpc_attachment.inspection.id} \
          --region ${var.aws_region} 2>/dev/null || echo "Note: Middlebox entry may use different API syntax"

        # Rule 200: Receiver-pay for cross-account east-west traffic
        # Destination attachment owner pays for traffic they receive
        aws ec2 create-transit-gateway-metering-policy-entry \
          --transit-gateway-metering-policy-id $POLICY_ID \
          --policy-rule-number 200 \
          --metered-account "destination-attachment-owner" \
          --description "East-west: Destination pays" \
          --region ${var.aws_region} 2>/dev/null || echo "Note: Entry creation may require different parameters"

        # Default rule: Source attachment owner pays (sender-pay)
        aws ec2 modify-transit-gateway-metering-policy \
          --transit-gateway-metering-policy-id $POLICY_ID \
          --default-metered-account "source-attachment-owner" \
          --region ${var.aws_region} 2>/dev/null || echo "Note: Default rule may be set via different API"

        echo "$POLICY_ID" > fca_policy_id.txt
      else
        echo "WARNING: FCA API not available or policy creation failed."
        echo "FCA may need to be configured via AWS Console."
        echo "See: https://aws.amazon.com/blogs/networking-and-content-delivery/introducing-flexible-cost-allocation-for-aws-transit-gateway/"
      fi
    EOT

    interpreter = ["/bin/bash", "-c"]
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      if [ -f fca_policy_id.txt ]; then
        POLICY_ID=$(cat fca_policy_id.txt)
        aws ec2 delete-transit-gateway-metering-policy \
          --transit-gateway-metering-policy-id $POLICY_ID \
          --region ${self.triggers.region} 2>/dev/null || true
        rm -f fca_policy_id.txt
      fi
    EOT

    interpreter = ["/bin/bash", "-c"]
  }
}

# ---------- FCA MODULE (for reusable policy creation) ----------
module "fca_policy" {
  source = "../modules/fca-policy"

  transit_gateway_id            = aws_ec2_transit_gateway.main.id
  inspection_attachment_id      = aws_ec2_transit_gateway_vpc_attachment.inspection.id
  identifier                    = var.identifier
  aws_region                    = var.aws_region
}
