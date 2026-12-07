param sqlServerName string
param outboundAddresses array

resource sql 'Microsoft.Sql/servers@2025-01-01' existing = {
  name: sqlServerName
}

resource firewall 'Microsoft.Sql/servers/firewallRules@2025-01-01' = [
  for (ip, index) in outboundAddresses: {
    parent: sql
    name: 'cms-egress-${index}'
    properties: {
      startIpAddress: ip
      endIpAddress: ip
    }
  }
]
