package kubernetes.admission

# Deny Ingress configs that allow legacy TLS versions (below TLS v1.3)
deny[msg] {
  input.request.kind.kind == "Ingress"
  annotations := input.request.object.metadata.annotations
  not is_tls_1_3_enforced(annotations)
  msg := sprintf("COMPLIANCE VIOLATION: Ingress '%v' must enforce TLS 1.3 only (RBI Section 5.4 mandate).", [input.request.object.metadata.name])
}

# Safely check TLS annotations
is_tls_1_3_enforced(annotations) {
  annotations["ingress.kubernetes.io/ssl-min-ver"] == "1.3"
}

is_tls_1_3_enforced(annotations) {
  annotations["nginx.ingress.kubernetes.io/ssl-ciphers"]
  annotations["nginx.ingress.kubernetes.io/ssl-protocols"] == "TLSv1.3"
}
