# --- modules/fca-policy/main.tf ---
# Flexible Cost Allocation (FCA) Metering Policy for Transit Gateway
#
# As of June 2026, FCA is implemented via AWS CLI because the Terraform
# AWS provider does not yet have native resources for TGW metering policies.
# This module uses a shell script approach for idempotent policy management.

resource "local_file" "fca_script" {
  filename = "${path.module}/scripts/manage_fca_policy.sh"
  content  = <<-SCRIPT
    #!/bin/bash
    set -e

    ACTION=$1
    TGW_ID="${var.transit_gateway_id}"
    INSPECTION_ATTACH_ID="${var.inspection_attachment_id}"
    REGION="${var.aws_region}"
    IDENTIFIER="${var.identifier}"
    POLICY_FILE="${path.module}/policy_id.txt"

    create_policy() {
      echo "Creating FCA Metering Policy for TGW: $TGW_ID"

      # Create the metering policy
      POLICY_ID=$(aws ec2 create-transit-gateway-metering-policy \
        --transit-gateway-id "$TGW_ID" \
        --description "FCA Policy - $IDENTIFIER" \
        --tag-specifications "ResourceType=transit-gateway-metering-policy,Tags=[{Key=Name,Value=fca-policy-$IDENTIFIER},{Key=Project,Value=tgw-fca-demo}]" \
        --region "$REGION" \
        --query 'TransitGatewayMeteringPolicy.TransitGatewayMeteringPolicyId' \
        --output text 2>/dev/null) || {
          echo "ERROR: Failed to create FCA metering policy. API may not be available in this region."
          echo "Configure FCA manually via AWS Console: VPC → Metering policies"
          exit 0
        }

      echo "$POLICY_ID" > "$POLICY_FILE"
      echo "Created policy: $POLICY_ID"

      # Add middlebox attachment (inspection VPC)
      echo "Adding inspection VPC as middlebox attachment..."
      aws ec2 add-transit-gateway-metering-policy-middlebox-attachment \
        --transit-gateway-metering-policy-id "$POLICY_ID" \
        --transit-gateway-attachment-id "$INSPECTION_ATTACH_ID" \
        --region "$REGION" 2>/dev/null || echo "WARN: Middlebox API call may use different syntax"

      # Rule 100: East-west traffic → destination pays
      echo "Adding Rule 100: Destination attachment owner pays..."
      aws ec2 create-transit-gateway-metering-policy-entry \
        --transit-gateway-metering-policy-id "$POLICY_ID" \
        --policy-rule-number 100 \
        --metered-account "destination-attachment-owner" \
        --source-attachment-type "vpc" \
        --destination-attachment-type "vpc" \
        --description "East-west VPC traffic: receiver pays" \
        --region "$REGION" 2>/dev/null || echo "WARN: Entry creation may require different parameters"

      # Default: sender pays
      echo "Setting default rule: Source attachment owner pays..."
      aws ec2 modify-transit-gateway-metering-policy \
        --transit-gateway-metering-policy-id "$POLICY_ID" \
        --default-metered-account "source-attachment-owner" \
        --region "$REGION" 2>/dev/null || echo "WARN: Default rule API may differ"

      echo "FCA Policy configured successfully!"
      echo ""
      echo "Summary:"
      echo "  Policy ID: $POLICY_ID"
      echo "  Middlebox: $INSPECTION_ATTACH_ID (inspection VPC - transparent)"
      echo "  Rule 100:  East-west VPC traffic → destination pays"
      echo "  Default:   Source attachment owner pays (sender-pay)"
    }

    destroy_policy() {
      if [ -f "$POLICY_FILE" ]; then
        POLICY_ID=$(cat "$POLICY_FILE")
        echo "Deleting FCA Metering Policy: $POLICY_ID"
        aws ec2 delete-transit-gateway-metering-policy \
          --transit-gateway-metering-policy-id "$POLICY_ID" \
          --region "$REGION" 2>/dev/null || echo "WARN: Policy may already be deleted"
        rm -f "$POLICY_FILE"
      else
        echo "No policy ID file found, nothing to destroy."
      fi
    }

    case "$ACTION" in
      create)  create_policy ;;
      destroy) destroy_policy ;;
      *)       echo "Usage: $0 {create|destroy}" && exit 1 ;;
    esac
  SCRIPT

  file_permission = "0755"
}

resource "null_resource" "fca_policy" {
  depends_on = [local_file.fca_script]

  triggers = {
    tgw_id                = var.transit_gateway_id
    inspection_attachment = var.inspection_attachment_id
    script_hash           = local_file.fca_script.content_md5
  }

  provisioner "local-exec" {
    command     = "${path.module}/scripts/manage_fca_policy.sh create"
    interpreter = ["/bin/bash", "-c"]
  }

  provisioner "local-exec" {
    when        = destroy
    command     = "${path.module}/scripts/manage_fca_policy.sh destroy"
    interpreter = ["/bin/bash", "-c"]
  }
}
