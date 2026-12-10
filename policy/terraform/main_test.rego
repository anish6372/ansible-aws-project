package main

import rego.v1

test_public_rds_denied if {
	count(deny) > 0 with input as {"resource": {"aws_db_instance": {"db": [{"storage_encrypted": true, "publicly_accessible": true}]}}}
}

test_unencrypted_rds_denied if {
	count(deny) > 0 with input as {"resource": {"aws_db_instance": {"db": [{"publicly_accessible": false}]}}}
}

test_good_rds_allowed if {
	count(deny) == 0 with input as {"resource": {"aws_db_instance": {"db": [{"storage_encrypted": true, "publicly_accessible": false}]}}}
}

test_imdsv1_denied if {
	count(deny) > 0 with input as {"resource": {"aws_instance": {"web": [{"metadata_options": [{"http_tokens": "optional"}]}]}}}
}

test_open_ssh_denied if {
	count(deny) > 0 with input as {"resource": {"aws_vpc_security_group_ingress_rule": {"ssh": [{"cidr_ipv4": "0.0.0.0/0", "from_port": 22}]}}}
}

test_public_https_allowed if {
	count(deny) == 0 with input as {"resource": {"aws_vpc_security_group_ingress_rule": {"https": [{"cidr_ipv4": "0.0.0.0/0", "from_port": 443}]}}}
}
