# Configuracion del proveedor de AWS
provider "aws" {
  region = var.region
}

# ==============================================================================
# 1. SECURITY GROUPS INDEPENDIENTES (ELB, EC2, RDS)
# ==============================================================================

resource "aws_security_group" "mi-sg-elb" {
  name        = "mi-security-group-terraform-elb-kp"
  description = "Security group para mi Application Load Balancer de terraform"
  vpc_id      = var.vpc_id

  tags = {
    Name = "mi-security-group-terraform-elb-kp"
  }
}

resource "aws_security_group" "mi-sg-ec2" {
  name        = "mi-security-group-terraform-ec2-kp"
  description = "Security group para mis instancias EC2 de la API RESTful"
  vpc_id      = var.vpc_id

  tags = {
    Name = "mi-security-group-terraform-ec2-kp"
  }
}

resource "aws_security_group" "mi-sg-rds" {
  name        = "mi-security-group-terraform-rds-kp"
  description = "Security group para la instancia RDS PostgreSQL"
  vpc_id      = var.vpc_id

  tags = {
    Name = "mi-security-group-terraform-rds-kp"
  }
}

# --- Reglas de ENTRADA - SG ELB ---
resource "aws_vpc_security_group_ingress_rule" "entrada_http_elb" {
  security_group_id = aws_security_group.mi-sg-elb.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

# --- Reglas de SALIDA - SG ELB ---
resource "aws_vpc_security_group_egress_rule" "salida_elb_a_ec2" {
  security_group_id            = aws_security_group.mi-sg-elb.id
  ip_protocol                  = "tcp"
  from_port                    = var.puerto_api
  to_port                      = var.puerto_api
  referenced_security_group_id = aws_security_group.mi-sg-ec2.id
}

# --- Reglas de ENTRADA - SG EC2 ---
resource "aws_vpc_security_group_ingress_rule" "entrada_api_desde_elb" {
  security_group_id            = aws_security_group.mi-sg-ec2.id
  ip_protocol                  = "tcp"
  from_port                    = var.puerto_api
  to_port                      = var.puerto_api
  referenced_security_group_id = aws_security_group.mi-sg-elb.id
}

resource "aws_vpc_security_group_ingress_rule" "entrada_ssh_ec2" {
  security_group_id = aws_security_group.mi-sg-ec2.id
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = var.ip_autorizada_ssh
}

# --- Reglas de SALIDA - SG EC2 ---
resource "aws_vpc_security_group_egress_rule" "salida_ec2_a_rds" {
  security_group_id            = aws_security_group.mi-sg-ec2.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.mi-sg-rds.id
}

resource "aws_vpc_security_group_egress_rule" "salida_internet_ec2" {
  security_group_id = aws_security_group.mi-sg-ec2.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# --- Reglas de ENTRADA - SG RDS ---
resource "aws_vpc_security_group_ingress_rule" "entrada_postgres_desde_ec2" {
  security_group_id            = aws_security_group.mi-sg-rds.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.mi-sg-ec2.id
}
# Salida SG RDS: No se requiere reglas de salida

# ==============================================================================
# 2. BASE DE DATOS AMAZON RDS POSTGRESQL (Single-AZ, Privada, Sin Cluster)
# ==============================================================================

resource "aws_db_subnet_group" "mi-db-subnet-group" {
  name       = "mi-db-subnet-group-kp"
  subnet_ids = var.subnets

  tags = {
    Name = "mi-db-subnet-group-kp"
  }
}

resource "aws_db_instance" "mi-rds-postgres" {
  identifier             = "mi-rds-postgres-kp"
  engine                 = "postgres"
  engine_version         = "16.11"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  storage_type           = "gp3"
  db_name                = var.db_nombre
  username               = var.db_usuario
  password               = var.db_password
  port                   = 5432
  multi_az               = false
  publicly_accessible    = false
  db_subnet_group_name   = aws_db_subnet_group.mi-db-subnet-group.name
  vpc_security_group_ids = [aws_security_group.mi-sg-rds.id]
  skip_final_snapshot    = true

  tags = {
    Name = "mi-rds-postgres-kp"
  }
}

# ==============================================================================
# 3. APPLICATION LOAD BALANCER (ALB), TARGET GROUP Y LISTENER
# ==============================================================================

// Crear el ALB publico
resource "aws_lb" "mi-alb" {
  name               = "mi-alb-terraform-kp"
  internal           = false
  load_balancer_type = "application"
  ip_address_type    = "ipv4"
  security_groups    = [aws_security_group.mi-sg-elb.id]
  subnets            = var.subnets

  tags = {
    Name = "mi-alb-terraform-kp"
  }
}

// Crear el Target Group
resource "aws_lb_target_group" "mi-target-group" {
  name                          = "mi-target-group-terraform-kp"
  port                          = var.puerto_api
  protocol                      = "HTTP"
  protocol_version              = "HTTP1"
  target_type                   = "instance"
  vpc_id                        = var.vpc_id
  load_balancing_algorithm_type = "round_robin"
  deregistration_delay          = 15

  health_check {
    enabled             = true
    protocol            = "HTTP"
    port                = var.puerto_api
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 15
    path                = "/health"
    matcher             = "200"
  }

  tags = {
    Name = "mi-target-group-terraform-kp"
  }
}

// Asociar las 3 instancias EC2 al Target Group
resource "aws_lb_target_group_attachment" "mi-target-group-attachment" {
  count            = var.cantidad_instancias
  target_group_arn = aws_lb_target_group.mi-target-group.arn
  target_id        = aws_instance.instancias_elb[count.index].id
  port             = var.puerto_api
}

// Creacion del Listener HTTP del ALB
resource "aws_lb_listener" "mi-listener" {
  load_balancer_arn = aws_lb.mi-alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.mi-target-group.arn
  }
}

# ==============================================================================
# 4. INSTANCIAS EC2 (3 instancias en distintas Zonas de Disponibilidad)
# ==============================================================================

resource "aws_instance" "instancias_elb" {
  count                       = var.cantidad_instancias
  ami                         = var.ami_id
  instance_type               = var.tipo_instancia
  key_name                    = var.nombre_llave
  subnet_id                   = var.subnets[count.index % length(var.subnets)]
  vpc_security_group_ids      = [aws_security_group.mi-sg-ec2.id]
  associate_public_ip_address = true
  user_data_replace_on_change = true

  user_data = <<-EOT
    #!/bin/bash
    set -euxo pipefail
    exec > >(tee /var/log/productos-api-bootstrap.log | logger -t user-data -s 2>/dev/console) 2>&1

    # 1. Configurar memoria swap de respaldo para compilacion de Quarkus en t3.micro
    if [ ! -f /swapfile ]; then
      dd if=/dev/zero of=/swapfile bs=1M count=1536
      chmod 600 /swapfile
      mkswap /swapfile
      swapon /swapfile
      echo '/swapfile none swap sw 0 0' >> /etc/fstab
    fi

    # 2. Instalar Java 21, Maven, Git y cliente PostgreSQL
    dnf install -y java-21-amazon-corretto-devel maven git
    dnf install -y postgresql16 || dnf install -y postgresql15 || dnf install -y postgresql

    # 3. Clonar el codigo fuente de la API RESTful desde GitHub
    mkdir -p /opt/productos-api
    rm -rf /opt/productos-api/repo
    git clone --depth 1 "${var.repo_api_url}" /opt/productos-api/repo

    # 4. Esperar disponibilidad de RDS PostgreSQL y preparar esquema automaticamente
    export PGPASSWORD='${var.db_password}'
    export PGSSLMODE='require'

    for intento in $(seq 1 60); do
      if pg_isready -h "${aws_db_instance.mi-rds-postgres.address}" -p "${aws_db_instance.mi-rds-postgres.port}" -U "${var.db_usuario}" -d "${var.db_nombre}"; then
        break
      fi
      sleep 5
    done

    {
      echo "SELECT pg_advisory_lock(20261229);"
      cat /opt/productos-api/repo/sql/schema.sql
      echo "SELECT pg_advisory_unlock(20261229);"
    } | psql -h "${aws_db_instance.mi-rds-postgres.address}" -p "${aws_db_instance.mi-rds-postgres.port}" -U "${var.db_usuario}" -d "${var.db_nombre}" -v ON_ERROR_STOP=1

    unset PGPASSWORD

    # 5. Compilar y empaquetar API RESTful Quarkus
    cd /opt/productos-api/repo
    export JAVA_HOME=/usr/lib/jvm/java-21-amazon-corretto
    export MAVEN_OPTS="-Xmx640m"
    mvn -B clean package -DskipTests -Dquarkus.package.jar.type=uber-jar
    cp target/*-runner.jar /opt/productos-api/productos-api.jar

    # 6. Obtener hostname, IP privada y AZ via IMDSv2 y registrar servicio systemd
    IMDS_TOKEN=$(curl -sS -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
    EC2_HOSTNAME=$(curl -sS -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" "http://169.254.169.254/latest/meta-data/local-hostname")
    EC2_PRIVATE_IP=$(curl -sS -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" "http://169.254.169.254/latest/meta-data/local-ipv4")
    EC2_AZ=$(curl -sS -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" "http://169.254.169.254/latest/meta-data/placement/availability-zone")

    cat > /opt/productos-api/productos-api.env <<EOF
    API_PORT=${var.puerto_api}
    DB_JDBC_URL=jdbc:postgresql://${aws_db_instance.mi-rds-postgres.address}:${aws_db_instance.mi-rds-postgres.port}/${var.db_nombre}?sslmode=require
    DB_USERNAME=${var.db_usuario}
    DB_PASSWORD=${var.db_password}
    EC2_HOSTNAME=$EC2_HOSTNAME
    EC2_PRIVATE_IP=$EC2_PRIVATE_IP
    EC2_AZ=$EC2_AZ
    EOF
    chmod 600 /opt/productos-api/productos-api.env

    cat > /etc/systemd/system/productos-api.service <<'EOF'
    [Unit]
    Description=API RESTful Productos - Java 21 Quarkus
    After=network-online.target
    Wants=network-online.target

    [Service]
    Type=simple
    WorkingDirectory=/opt/productos-api
    EnvironmentFile=/opt/productos-api/productos-api.env
    ExecStart=/usr/bin/java -Xms128m -Xmx384m -jar /opt/productos-api/productos-api.jar
    Restart=always
    RestartSec=5

    [Install]
    WantedBy=multi-user.target
    EOF

    systemctl daemon-reload
    systemctl enable --now productos-api.service
  EOT

  tags = {
    Name = "instancia-api-${count.index + 1}-kp"
  }

  depends_on = [aws_db_instance.mi-rds-postgres]
}
