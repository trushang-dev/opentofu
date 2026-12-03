# Network module: Creates VPC, subnets, NAT gateways, and route tables for 3-tier architecture

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  
  tags = {
    Name = "${var.name}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  
  tags = {
    Name = "${var.name}-igw"
  }
}

# Public subnets (for ALB and NAT gateways)
resource "aws_subnet" "public" {
  count             = length(var.azs)
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index * 10)
  availability_zone = var.azs[count.index]
  
  tags = {
    Name = "${var.name}-public-${var.azs[count.index]}"
    Tier = "public"
  }
}

# App subnets (for EC2 instances)
resource "aws_subnet" "app" {
  count             = length(var.azs)
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 10 + count.index * 10)
  availability_zone = var.azs[count.index]
  
  tags = {
    Name = "${var.name}-app-${var.azs[count.index]}"
    Tier = "app"
  }
}

# Data subnets (for RDS)
resource "aws_subnet" "data" {
  count             = length(var.azs)
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 20 + count.index * 10)
  availability_zone = var.azs[count.index]
  
  tags = {
    Name = "${var.name}-data-${var.azs[count.index]}"
    Tier = "data"
  }
}

# EIPs for NAT gateways
resource "aws_eip" "nat" {
  count = var.single_nat_gateway ? 1 : length(var.azs)
  
  domain = "vpc"
  
  tags = {
    Name = var.single_nat_gateway ? "${var.name}-nat-eip" : "${var.name}-nat-eip-${var.azs[count.index]}"
  }
}

# NAT gateways
resource "aws_nat_gateway" "main" {
  count = var.single_nat_gateway ? 1 : length(var.azs)
  
  allocation_id = var.single_nat_gateway ? aws_eip.nat[0].id : aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[var.single_nat_gateway ? 0 : count.index].id
  
  tags = {
    Name = var.single_nat_gateway ? "${var.name}-nat" : "${var.name}-nat-${var.azs[count.index]}"
  }
}

# Public route table (routes to IGW)
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  
  tags = {
    Name = "${var.name}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  count = length(var.azs)
  
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# App route tables (one per AZ, routes to NAT gateway)
resource "aws_route_table" "app" {
  count = length(var.azs)
  
  vpc_id = aws_vpc.main.id
  
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = var.single_nat_gateway ? aws_nat_gateway.main[0].id : aws_nat_gateway.main[count.index].id
  }
  
  tags = {
    Name = "${var.name}-app-rt-${var.azs[count.index]}"
  }
}

resource "aws_route_table_association" "app" {
  count = length(var.azs)
  
  subnet_id      = aws_subnet.app[count.index].id
  route_table_id = aws_route_table.app[count.index].id
}

# Data route table (no internet access)
resource "aws_route_table" "data" {
  vpc_id = aws_vpc.main.id
  
  tags = {
    Name = "${var.name}-data-rt"
  }
}

resource "aws_route_table_association" "data" {
  count = length(var.azs)
  
  subnet_id      = aws_subnet.data[count.index].id
  route_table_id = aws_route_table.data.id
}