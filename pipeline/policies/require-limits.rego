package kubernetes.admission

# Enforce resource limits (memory and CPU) on all Pod containers
deny[msg] {
  input.request.kind.kind == "Pod"
  container := input.request.object.spec.containers[_]
  not has_memory_limit(container)
  msg := sprintf("CRITICAL CONFIGURATION ERROR: Memory limit is required for container: %v", [container.name])
}

deny[msg] {
  input.request.kind.kind == "Pod"
  container := input.request.object.spec.containers[_]
  not has_cpu_limit(container)
  msg := sprintf("CRITICAL CONFIGURATION ERROR: CPU limit is required for container: %v", [container.name])
}

# Support for Deployments
deny[msg] {
  input.request.kind.kind == "Deployment"
  container := input.request.object.spec.template.spec.containers[_]
  not has_memory_limit(container)
  msg := sprintf("CRITICAL CONFIGURATION ERROR: Memory limit is required in Deployment for container: %v", [container.name])
}

deny[msg] {
  input.request.kind.kind == "Deployment"
  container := input.request.object.spec.template.spec.containers[_]
  not has_cpu_limit(container)
  msg := sprintf("CRITICAL CONFIGURATION ERROR: CPU limit is required in Deployment for container: %v", [container.name])
}

# Helper functions to safely check nested fields without undefined evaluation errors
has_memory_limit(container) {
  container.resources.limits.memory
}

has_cpu_limit(container) {
  container.resources.limits.cpu
}
