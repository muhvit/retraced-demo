output "namespace" {
  description = "Namespace used for the deployment."
  value       = kubernetes_namespace_v1.this.metadata[0].name
}

output "demo_ui_service_name" {
  description = "Service name for the demo UI."
  value       = kubernetes_service_v1.demo_ui.metadata[0].name
}

output "retraced_api_service_name" {
  description = "Service name for the Retraced API."
  value       = kubernetes_service_v1.retraced_api.metadata[0].name
}

output "demo_ui_url" {
  description = "Preferred demo UI URL."
  value       = var.ingress_enabled ? "http://${var.ingress_host}" : "http://${kubernetes_service_v1.demo_ui.metadata[0].name}.${kubernetes_namespace_v1.this.metadata[0].name}.svc.cluster.local:4000"
}
