#!/bin/bash

trap "echo Stopping server...; exit 0" SIGINT SIGTERM

# Listen on TCP 4443 with mutual TLS
openssl s_server \
	-accept 4443 \
	-cert myserver.crt \
	-key myserver.key \
	-CAfile myrootca.crt
	-Verify 1
