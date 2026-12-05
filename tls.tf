# CA própria do cluster: RabbitMQ (amqps) e Redis (rediss) usam um certificado
# assinado por ela, e os pods das aplicações confiam nela com NODE_EXTRA_CA_CERTS.
resource "tls_private_key" "ca" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem       = tls_private_key.ca.private_key_pem
  is_ca_certificate     = true
  validity_period_hours = 24 * 365 * 2
  allowed_uses          = ["cert_signing", "crl_signing"]

  subject {
    common_name  = "${local.name} CA interna"
    organization = "FIAP X"
  }
}

resource "tls_private_key" "servidor" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_cert_request" "servidor" {
  private_key_pem = tls_private_key.servidor.private_key_pem
  dns_names = flatten([
    for servico in ["rabbitmq", "redis"] : [
      "${servico}.plataforma.svc.cluster.local",
      "${servico}.plataforma.svc",
    ]
  ])

  subject {
    common_name  = "plataforma.svc.cluster.local"
    organization = "FIAP X"
  }
}

resource "tls_locally_signed_cert" "servidor" {
  cert_request_pem      = tls_cert_request.servidor.cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = 24 * 365
  early_renewal_hours   = 24 * 30 # um apply no último mês renova
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth"]
}
