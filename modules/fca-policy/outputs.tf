output "policy_script_path" {
  description = "Path to the FCA management script"
  value       = local_file.fca_script.filename
}
