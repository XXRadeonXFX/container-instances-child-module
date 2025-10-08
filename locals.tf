locals {
  oidc_tenant     = "d2d2794a-61cc-4823-9690-8e288fd554cc"
  oidc_issuer_url = "https://login.microsoftonline.com/${local.oidc_tenant}/v2.0"
  redis_host      = "localhost"
  redis_port      = 6379
}