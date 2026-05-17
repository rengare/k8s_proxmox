output "k3s_nodes" {
  description = "Provisioned VM names and IPs"
  value = {
    for name, cfg in local.cluster_nodes :
    name => cfg.ip
  }
}
