package kubernetes.admission

# Deny containers that run in privileged mode
deny[msg] {
  input.request.kind.kind == "Pod"
  container := input.request.object.spec.containers[_]
  container.securityContext.privileged == true
  msg := sprintf("CRITICAL SECURITY VIOLATION: Privileged container not allowed: %v", [container.name])
}

# Support checking deployed Deployments as well as raw Pods
deny[msg] {
  input.request.kind.kind == "Deployment"
  container := input.request.object.spec.template.spec.containers[_]
  container.securityContext.privileged == true
  msg := sprintf("CRITICAL SECURITY VIOLATION: Privileged container not allowed in Deployment: %v", [container.name])
}
