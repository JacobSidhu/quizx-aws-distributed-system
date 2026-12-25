# The network everything else lives in. Subnets are in subnets.tf.
resource "aws_vpc" "main" {
  # Address range for the whole network; subnets are carved from it.
  cidr_block = local.project.vpc_cidr

  # EKS needs both for worker nodes to join the cluster.
  enable_dns_support   = local.project.enable_dns_support
  enable_dns_hostnames = local.project.enable_dns_hostnames

  tags = local.common_tags
}

resource "aws_subnet" "public_1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = local.project.public_subnet_1_cidr
  availability_zone       = local.project.public_subnet_1_az
  map_public_ip_on_launch = false
  tags                    = local.common_tags
}

resource "aws_subnet" "public_2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = local.project.public_subnet_2_cidr
  availability_zone       = local.project.public_subnet_2_az
  map_public_ip_on_launch = false
  tags                    = local.common_tags
}

resource "aws_subnet" "private_1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = local.project.private_subnet_1_cidr
  availability_zone = local.project.private_subnet_1_az
  tags              = local.common_tags
}

resource "aws_subnet" "private_2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = local.project.private_subnet_2_cidr
  availability_zone = local.project.private_subnet_2_az
  tags              = local.common_tags
}

# Internet access for the public subnets, where the ALB sits.
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = local.common_tags
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = local.project.public_route_cidr
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = local.common_tags
}

resource "aws_route_table_association" "public_1" {
  subnet_id      = aws_subnet.public_1.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_2" {
  subnet_id      = aws_subnet.public_2.id
  route_table_id = aws_route_table.public.id
}

# Private subnets have no internet route. The S3 endpoint adds its own route here.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  tags   = local.common_tags
}

resource "aws_route_table_association" "private_1" {
  subnet_id      = aws_subnet.private_1.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_2" {
  subnet_id      = aws_subnet.private_2.id
  route_table_id = aws_route_table.private.id
}
