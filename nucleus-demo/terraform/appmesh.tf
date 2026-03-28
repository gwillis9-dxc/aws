# ─────────────────────────────────────────────────────────────────────────────
# AWS App Mesh — Nucleus Service Mesh
#
# Provides mTLS, traffic routing, retries and observability between
# Nucleus microservices. Sidecars injected automatically by the
# App Mesh controller running on EKS.
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_appmesh_mesh" "nucleus" {
  name = "${local.name_prefix}-mesh"

  spec {
    egress_filter {
      type = "ALLOW_ALL"
    }
  }

  tags = { Name = "${local.name_prefix}-mesh" }
}

# ── Virtual Nodes ─────────────────────────────────────────────────────────────

resource "aws_appmesh_virtual_node" "nucleus_core" {
  name      = "nucleus-core"
  mesh_name = aws_appmesh_mesh.nucleus.name

  spec {
    listener {
      port_mapping {
        port     = local.nucleus_ports.core
        protocol = "http"
      }

      health_check {
        protocol            = "http"
        path                = "/health"
        healthy_threshold   = 2
        unhealthy_threshold = 3
        timeout_millis      = 2000
        interval_millis     = 5000
      }
    }

    service_discovery {
      aws_cloud_map {
        namespace_name = aws_service_discovery_private_dns_namespace.nucleus.name
        service_name   = "nucleus-core"
      }
    }

    logging {
      access_log {
        file {
          path = "/dev/stdout"
        }
      }
    }
  }
}

resource "aws_appmesh_virtual_node" "nucleus_api" {
  name      = "nucleus-api"
  mesh_name = aws_appmesh_mesh.nucleus.name

  spec {
    listener {
      port_mapping {
        port     = local.nucleus_ports.api
        protocol = "http"
      }

      health_check {
        protocol            = "http"
        path                = "/health"
        healthy_threshold   = 2
        unhealthy_threshold = 3
        timeout_millis      = 2000
        interval_millis     = 5000
      }
    }

    backend {
      virtual_service {
        virtual_service_name = aws_appmesh_virtual_service.nucleus_core.name
      }
    }

    service_discovery {
      aws_cloud_map {
        namespace_name = aws_service_discovery_private_dns_namespace.nucleus.name
        service_name   = "nucleus-api"
      }
    }

    logging {
      access_log {
        file { path = "/dev/stdout" }
      }
    }
  }
}

resource "aws_appmesh_virtual_node" "nucleus_worker" {
  name      = "nucleus-worker"
  mesh_name = aws_appmesh_mesh.nucleus.name

  spec {
    listener {
      port_mapping {
        port     = local.nucleus_ports.worker
        protocol = "http"
      }
    }

    backend {
      virtual_service {
        virtual_service_name = aws_appmesh_virtual_service.nucleus_core.name
      }
    }

    service_discovery {
      aws_cloud_map {
        namespace_name = aws_service_discovery_private_dns_namespace.nucleus.name
        service_name   = "nucleus-worker"
      }
    }
  }
}

# ── Virtual Routers & Routes ──────────────────────────────────────────────────

resource "aws_appmesh_virtual_router" "nucleus_core" {
  name      = "nucleus-core-router"
  mesh_name = aws_appmesh_mesh.nucleus.name

  spec {
    listener {
      port_mapping {
        port     = local.nucleus_ports.core
        protocol = "http"
      }
    }
  }
}

resource "aws_appmesh_route" "nucleus_core_http" {
  name                = "nucleus-core-http-route"
  mesh_name           = aws_appmesh_mesh.nucleus.name
  virtual_router_name = aws_appmesh_virtual_router.nucleus_core.name

  spec {
    http_route {
      match {
        prefix = "/"
      }

      action {
        weighted_target {
          virtual_node = aws_appmesh_virtual_node.nucleus_core.name
          weight       = 100
        }
      }

      retry_policy {
        http_retry_events = ["server-error", "gateway-error"]
        max_retries       = 3
        per_retry_timeout {
          unit  = "ms"
          value = 2000
        }
      }

      timeout {
        per_request {
          unit  = "s"
          value = 15
        }
      }
    }
  }
}

# ── Virtual Services ──────────────────────────────────────────────────────────

resource "aws_appmesh_virtual_service" "nucleus_core" {
  name      = "nucleus-core.nucleus.svc.cluster.local"
  mesh_name = aws_appmesh_mesh.nucleus.name

  spec {
    provider {
      virtual_router {
        virtual_router_name = aws_appmesh_virtual_router.nucleus_core.name
      }
    }
  }
}

resource "aws_appmesh_virtual_service" "nucleus_api" {
  name      = "nucleus-api.nucleus.svc.cluster.local"
  mesh_name = aws_appmesh_mesh.nucleus.name

  spec {
    provider {
      virtual_node {
        virtual_node_name = aws_appmesh_virtual_node.nucleus_api.name
      }
    }
  }
}

# ── AWS Cloud Map: Service Discovery ─────────────────────────────────────────

resource "aws_service_discovery_private_dns_namespace" "nucleus" {
  name        = "nucleus.local"
  vpc         = aws_vpc.nucleus.id
  description = "Private DNS namespace for Nucleus service mesh"

  tags = { Name = "nucleus.local" }
}

resource "aws_service_discovery_service" "nucleus_core" {
  name = "nucleus-core"

  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.nucleus.id

    dns_records {
      ttl  = 10
      type = "A"
    }

    routing_policy = "MULTIVALUE"
  }

  health_check_custom_config {
    failure_threshold = 1
  }
}

resource "aws_service_discovery_service" "nucleus_api" {
  name = "nucleus-api"

  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.nucleus.id

    dns_records {
      ttl  = 10
      type = "A"
    }

    routing_policy = "MULTIVALUE"
  }

  health_check_custom_config {
    failure_threshold = 1
  }
}

resource "aws_service_discovery_service" "nucleus_worker" {
  name = "nucleus-worker"

  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.nucleus.id

    dns_records {
      ttl  = 10
      type = "A"
    }

    routing_policy = "MULTIVALUE"
  }

  health_check_custom_config {
    failure_threshold = 1
  }
}
