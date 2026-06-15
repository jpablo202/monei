# ── SNS Topic para alertas ────────────────────────────────────────────────────
resource "aws_sns_topic" "alerts" {
  name              = "${var.name_prefix}-alerts"
  kms_master_key_id = "alias/aws/sns"
}

resource "aws_sns_topic_subscription" "email" {
  count     = length(var.alert_emails)
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_emails[count.index]
}

# ══════════════════════════════════════════════════════════════════════════════
# ALARMAS ECS / API SERVER
# ══════════════════════════════════════════════════════════════════════════════

resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high" {
  alarm_name          = "${var.name_prefix}-ecs-cpu-high"
  alarm_description   = "CPU del servicio ECS supera 80%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }
}

resource "aws_cloudwatch_metric_alarm" "ecs_memory_high" {
  alarm_name          = "${var.name_prefix}-ecs-memory-high"
  alarm_description   = "Memoria del servicio ECS supera 85%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 85
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }
}

resource "aws_cloudwatch_metric_alarm" "ecs_task_count_low" {
  alarm_name          = "${var.name_prefix}-ecs-tasks-low"
  alarm_description   = "Número de tareas ECS corriendo por debajo del mínimo esperado"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  period              = 60
  statistic           = "Minimum"
  threshold           = 1
  treat_missing_data  = "breaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    ClusterName = var.ecs_cluster_name
    ServiceName = var.ecs_service_name
  }
}

# ══════════════════════════════════════════════════════════════════════════════
# ALARMAS ALB
# ══════════════════════════════════════════════════════════════════════════════

resource "aws_cloudwatch_metric_alarm" "alb_5xx_high" {
  alarm_name          = "${var.name_prefix}-alb-5xx-high"
  alarm_description   = "Tasa de errores 5xx del ALB supera 5%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  threshold           = 5
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  metric_query {
    id          = "error_rate"
    expression  = "100 * errors / MAX([errors, requests])"
    label       = "5xx Error Rate %"
    return_data = true
  }

  metric_query {
    id = "errors"
    metric {
      metric_name = "HTTPCode_Target_5XX_Count"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
    }
  }

  metric_query {
    id = "requests"
    metric {
      metric_name = "RequestCount"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_4xx_high" {
  alarm_name          = "${var.name_prefix}-alb-4xx-high"
  alarm_description   = "Tasa de errores 4xx supera 10% (posible ataque o bug)"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  threshold           = 10
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  metric_query {
    id          = "error_rate_4xx"
    expression  = "100 * errors / MAX([errors, requests])"
    label       = "4xx Error Rate %"
    return_data = true
  }

  metric_query {
    id = "errors"
    metric {
      metric_name = "HTTPCode_Target_4XX_Count"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
    }
  }

  metric_query {
    id = "requests"
    metric {
      metric_name = "RequestCount"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"
      dimensions  = { LoadBalancer = var.alb_arn_suffix }
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "alb_latency_high" {
  alarm_name          = "${var.name_prefix}-alb-latency-high"
  alarm_description   = "Latencia P99 del ALB supera 3 segundos"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  extended_statistic  = "p99"
  threshold           = 3
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = { LoadBalancer = var.alb_arn_suffix }
}

resource "aws_cloudwatch_metric_alarm" "alb_unhealthy_hosts" {
  alarm_name          = "${var.name_prefix}-alb-unhealthy-hosts"
  alarm_description   = "Hay hosts unhealthy en el target group del ALB"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
    TargetGroup  = var.alb_target_group_arn_suffix
  }
}

# ══════════════════════════════════════════════════════════════════════════════
# ALARMAS RDS
# ══════════════════════════════════════════════════════════════════════════════

resource "aws_cloudwatch_metric_alarm" "rds_cpu_high" {
  alarm_name          = "${var.name_prefix}-rds-cpu-high"
  alarm_description   = "CPU de RDS supera 75%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 60
  statistic           = "Average"
  threshold           = 75
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = { DBInstanceIdentifier = var.rds_instance_id }
}

resource "aws_cloudwatch_metric_alarm" "rds_connections_high" {
  alarm_name          = "${var.name_prefix}-rds-connections-high"
  alarm_description   = "Conexiones a RDS supera 80% del límite de la instancia"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 60
  statistic           = "Average"
  threshold           = var.rds_max_connections_threshold
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = { DBInstanceIdentifier = var.rds_instance_id }
}

resource "aws_cloudwatch_metric_alarm" "rds_free_storage_low" {
  alarm_name          = "${var.name_prefix}-rds-storage-low"
  alarm_description   = "Almacenamiento libre en RDS menor a 5 GB"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Minimum"
  threshold           = 5368709120 # 5 GB en bytes
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = { DBInstanceIdentifier = var.rds_instance_id }
}

resource "aws_cloudwatch_metric_alarm" "rds_freeable_memory_low" {
  alarm_name          = "${var.name_prefix}-rds-memory-low"
  alarm_description   = "Memoria disponible en RDS menor a 256 MB"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "FreeableMemory"
  namespace           = "AWS/RDS"
  period              = 60
  statistic           = "Average"
  threshold           = 268435456 # 256 MB en bytes
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]

  dimensions = { DBInstanceIdentifier = var.rds_instance_id }
}

resource "aws_cloudwatch_metric_alarm" "rds_replica_lag" {
  count               = var.rds_has_replica ? 1 : 0
  alarm_name          = "${var.name_prefix}-rds-replica-lag"
  alarm_description   = "Lag de la réplica RDS supera 30 segundos"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "ReplicaLag"
  namespace           = "AWS/RDS"
  period              = 60
  statistic           = "Average"
  threshold           = 30
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = { DBInstanceIdentifier = var.rds_instance_id }
}

# ══════════════════════════════════════════════════════════════════════════════
# METRIC FILTERS – logs de la aplicación (ECS)
# ══════════════════════════════════════════════════════════════════════════════

resource "aws_cloudwatch_log_metric_filter" "api_errors" {
  name           = "${var.name_prefix}-api-error-count"
  log_group_name = var.ecs_log_group_name
  pattern        = "?ERROR ?error ?Error ?FATAL ?fatal"

  metric_transformation {
    name          = "ApiErrorCount"
    namespace     = "${var.name_prefix}/Application"
    value         = "1"
    default_value = "0"
    unit          = "Count"
  }
}

resource "aws_cloudwatch_metric_alarm" "api_error_rate_high" {
  alarm_name          = "${var.name_prefix}-api-app-errors-high"
  alarm_description   = "Errores en logs de aplicación superan 20 en 5 minutos"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "ApiErrorCount"
  namespace           = "${var.name_prefix}/Application"
  period              = 300
  statistic           = "Sum"
  threshold           = 20
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_log_metric_filter" "api_slow_queries" {
  name           = "${var.name_prefix}-slow-query-count"
  log_group_name = var.rds_log_group_name
  pattern        = "[date, time, pid, user, db, duration > 1000, ...]"

  metric_transformation {
    name          = "SlowQueryCount"
    namespace     = "${var.name_prefix}/Database"
    value         = "1"
    default_value = "0"
    unit          = "Count"
  }
}

resource "aws_cloudwatch_metric_alarm" "slow_queries_high" {
  alarm_name          = "${var.name_prefix}-slow-queries-high"
  alarm_description   = "Más de 10 queries lentas (>1s) en 5 minutos"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "SlowQueryCount"
  namespace           = "${var.name_prefix}/Database"
  period              = 300
  statistic           = "Sum"
  threshold           = 10
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}

# ══════════════════════════════════════════════════════════════════════════════
# ALARMAS NAT GATEWAY (detectar cuello de botella en tráfico a Mbanq)
# ══════════════════════════════════════════════════════════════════════════════

resource "aws_cloudwatch_metric_alarm" "nat_error_port_alloc" {
  for_each = {
    a = var.nat_gateway_a_id
    b = var.nat_gateway_b_id
  }

  alarm_name          = "${var.name_prefix}-nat-${each.key}-port-alloc-error"
  alarm_description   = "NAT Gateway ${upper(each.key)} tiene errores de asignación de puertos"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "ErrorPortAllocation"
  namespace           = "AWS/NATGateway"
  period              = 60
  statistic           = "Sum"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = { NatGatewayId = each.value }
}

resource "aws_cloudwatch_metric_alarm" "nat_packets_drop" {
  for_each = {
    a = var.nat_gateway_a_id
    b = var.nat_gateway_b_id
  }

  alarm_name          = "${var.name_prefix}-nat-${each.key}-packets-drop"
  alarm_description   = "NAT Gateway ${upper(each.key)} está descartando paquetes"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "PacketsDropCount"
  namespace           = "AWS/NATGateway"
  period              = 60
  statistic           = "Sum"
  threshold           = 100
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = { NatGatewayId = each.value }
}

# ══════════════════════════════════════════════════════════════════════════════
# CLOUDWATCH DASHBOARD
# ══════════════════════════════════════════════════════════════════════════════

resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.name_prefix}-overview"

  dashboard_body = jsonencode({
    widgets = [

      # ── Fila 1: Título ────────────────────────────────────────────────────
      {
        type   = "text"
        x      = 0; y = 0; width = 24; height = 2
        properties = {
          markdown = "# ${upper(var.name_prefix)} — Overview\nRegión: `${var.aws_region}` | Actualizado automáticamente cada minuto"
        }
      },

      # ── Fila 2: ECS CPU y Memoria ─────────────────────────────────────────
      {
        type = "metric"; x = 0; y = 2; width = 8; height = 6
        properties = {
          title  = "ECS — CPU Utilization %"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [[
            "AWS/ECS", "CPUUtilization",
            "ClusterName", var.ecs_cluster_name,
            "ServiceName", var.ecs_service_name,
            { label = "CPU %" }
          ]]
          annotations = { horizontal = [{ value = 80, label = "Umbral alerta", color = "#ff6961" }] }
          yAxis = { left = { min = 0, max = 100 } }
        }
      },
      {
        type = "metric"; x = 8; y = 2; width = 8; height = 6
        properties = {
          title  = "ECS — Memory Utilization %"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [[
            "AWS/ECS", "MemoryUtilization",
            "ClusterName", var.ecs_cluster_name,
            "ServiceName", var.ecs_service_name,
            { label = "Memoria %" }
          ]]
          annotations = { horizontal = [{ value = 85, label = "Umbral alerta", color = "#ff6961" }] }
          yAxis = { left = { min = 0, max = 100 } }
        }
      },
      {
        type = "metric"; x = 16; y = 2; width = 8; height = 6
        properties = {
          title  = "ECS — Running Tasks"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [[
            "ECS/ContainerInsights", "RunningTaskCount",
            "ClusterName", var.ecs_cluster_name,
            "ServiceName", var.ecs_service_name,
            { label = "Tareas activas" }
          ]]
        }
      },

      # ── Fila 3: ALB Requests y Errores ────────────────────────────────────
      {
        type = "metric"; x = 0; y = 8; width = 8; height = 6
        properties = {
          title  = "ALB — Request Count"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Sum"
          period = 60
          metrics = [[
            "AWS/ApplicationELB", "RequestCount",
            "LoadBalancer", var.alb_arn_suffix,
            { label = "Requests/min", color = "#2196F3" }
          ]]
        }
      },
      {
        type = "metric"; x = 8; y = 8; width = 8; height = 6
        properties = {
          title  = "ALB — HTTP Error Rates"
          region = var.aws_region
          view   = "timeSeries"
          period = 60
          metrics = [
            [
              "AWS/ApplicationELB", "HTTPCode_Target_5XX_Count",
              "LoadBalancer", var.alb_arn_suffix,
              { label = "5xx Errors", color = "#E53935", stat = "Sum" }
            ],
            [
              "AWS/ApplicationELB", "HTTPCode_Target_4XX_Count",
              "LoadBalancer", var.alb_arn_suffix,
              { label = "4xx Errors", color = "#FB8C00", stat = "Sum" }
            ]
          ]
        }
      },
      {
        type = "metric"; x = 16; y = 8; width = 8; height = 6
        properties = {
          title  = "ALB — Response Latency (ms)"
          region = var.aws_region
          view   = "timeSeries"
          period = 60
          metrics = [
            [
              "AWS/ApplicationELB", "TargetResponseTime",
              "LoadBalancer", var.alb_arn_suffix,
              { label = "P50", stat = "p50", color = "#4CAF50" }
            ],
            [
              "AWS/ApplicationELB", "TargetResponseTime",
              "LoadBalancer", var.alb_arn_suffix,
              { label = "P95", stat = "p95", color = "#FF9800" }
            ],
            [
              "AWS/ApplicationELB", "TargetResponseTime",
              "LoadBalancer", var.alb_arn_suffix,
              { label = "P99", stat = "p99", color = "#F44336" }
            ]
          ]
          annotations = { horizontal = [{ value = 3, label = "SLA 3s", color = "#ff6961" }] }
        }
      },

      # ── Fila 4: RDS ───────────────────────────────────────────────────────
      {
        type = "metric"; x = 0; y = 14; width = 6; height = 6
        properties = {
          title  = "RDS — CPU %"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [[
            "AWS/RDS", "CPUUtilization",
            "DBInstanceIdentifier", var.rds_instance_id,
            { label = "CPU %" }
          ]]
          yAxis = { left = { min = 0, max = 100 } }
        }
      },
      {
        type = "metric"; x = 6; y = 14; width = 6; height = 6
        properties = {
          title  = "RDS — Conexiones activas"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [[
            "AWS/RDS", "DatabaseConnections",
            "DBInstanceIdentifier", var.rds_instance_id,
            { label = "Conexiones" }
          ]]
          annotations = { horizontal = [{ value = var.rds_max_connections_threshold, label = "Límite", color = "#ff6961" }] }
        }
      },
      {
        type = "metric"; x = 12; y = 14; width = 6; height = 6
        properties = {
          title  = "RDS — Free Storage (GB)"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Minimum"
          period = 300
          metrics = [[
            { expression = "m1/1073741824", label = "Storage libre GB", id = "e1" }
          ]]
          metrics = [
            [{ id = "e1", expression = "m1/1073741824", label = "Storage libre GB" }],
            [
              "AWS/RDS", "FreeStorageSpace",
              "DBInstanceIdentifier", var.rds_instance_id,
              { id = "m1", visible = false, stat = "Minimum" }
            ]
          ]
          annotations = { horizontal = [{ value = 5, label = "5 GB mínimo", color = "#ff6961" }] }
        }
      },
      {
        type = "metric"; x = 18; y = 14; width = 6; height = 6
        properties = {
          title  = "RDS — Read/Write IOPS"
          region = var.aws_region
          view   = "timeSeries"
          period = 60
          metrics = [
            [
              "AWS/RDS", "ReadIOPS",
              "DBInstanceIdentifier", var.rds_instance_id,
              { label = "Read IOPS", stat = "Average", color = "#2196F3" }
            ],
            [
              "AWS/RDS", "WriteIOPS",
              "DBInstanceIdentifier", var.rds_instance_id,
              { label = "Write IOPS", stat = "Average", color = "#9C27B0" }
            ]
          ]
        }
      },

      # ── Fila 5: NAT Gateways (tráfico a Mbanq) ────────────────────────────
      {
        type = "metric"; x = 0; y = 20; width = 12; height = 6
        properties = {
          title  = "NAT Gateway A — Tráfico hacia Mbanq API (bytes)"
          region = var.aws_region
          view   = "timeSeries"
          period = 60
          metrics = [
            [
              "AWS/NATGateway", "BytesOutToDestination",
              "NatGatewayId", var.nat_gateway_a_id,
              { label = "Salida a Mbanq API", stat = "Sum", color = "#00BCD4" }
            ],
            [
              "AWS/NATGateway", "BytesInFromDestination",
              "NatGatewayId", var.nat_gateway_a_id,
              { label = "Entrada desde Mbanq API", stat = "Sum", color = "#009688" }
            ]
          ]
        }
      },
      {
        type = "metric"; x = 12; y = 20; width = 12; height = 6
        properties = {
          title  = "NAT Gateway B — Tráfico hacia Mbanq Backoffice (bytes)"
          region = var.aws_region
          view   = "timeSeries"
          period = 60
          metrics = [
            [
              "AWS/NATGateway", "BytesOutToDestination",
              "NatGatewayId", var.nat_gateway_b_id,
              { label = "Salida a Backoffice", stat = "Sum", color = "#8BC34A" }
            ],
            [
              "AWS/NATGateway", "BytesInFromDestination",
              "NatGatewayId", var.nat_gateway_b_id,
              { label = "Entrada desde Backoffice", stat = "Sum", color = "#4CAF50" }
            ]
          ]
        }
      },

      # ── Fila 6: Errores de aplicación (custom metrics) ────────────────────
      {
        type = "metric"; x = 0; y = 26; width = 12; height = 6
        properties = {
          title  = "App — Errores en logs ECS"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Sum"
          period = 300
          metrics = [[
            "${var.name_prefix}/Application", "ApiErrorCount",
            { label = "Errores/5min", color = "#F44336" }
          ]]
          annotations = { horizontal = [{ value = 20, label = "Umbral alerta", color = "#ff6961" }] }
        }
      },
      {
        type = "metric"; x = 12; y = 26; width = 12; height = 6
        properties = {
          title  = "DB — Slow Queries (>1s)"
          region = var.aws_region
          view   = "timeSeries"
          stat   = "Sum"
          period = 300
          metrics = [[
            "${var.name_prefix}/Database", "SlowQueryCount",
            { label = "Slow queries/5min", color = "#FF9800" }
          ]]
          annotations = { horizontal = [{ value = 10, label = "Umbral alerta", color = "#ff6961" }] }
        }
      },

      # ── Fila 7: Estado de alarmas (resumen) ───────────────────────────────
      {
        type = "alarm"; x = 0; y = 32; width = 24; height = 6
        properties = {
          title = "Estado de alarmas"
          alarms = [
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-ecs-cpu-high",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-ecs-memory-high",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-ecs-tasks-low",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-alb-5xx-high",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-alb-latency-high",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-alb-unhealthy-hosts",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-rds-cpu-high",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-rds-storage-low",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-rds-connections-high",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-vpn-office-a-tunnel-down",
            "arn:aws:cloudwatch:${var.aws_region}:${data.aws_caller_identity.current.account_id}:alarm:${var.name_prefix}-vpn-office-b-tunnel-down",
          ]
        }
      }
    ]
  })
}

data "aws_caller_identity" "current" {}
