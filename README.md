# Two-Way SSL (Mutual TLS) Setup and Troubleshooting Guide

## 📌 Overview
This document summarizes the steps, commands, and troubleshooting notes from setting up and testing **two-way SSL (mutual TLS)** between a MacOS server and a Windows/Linux client using OpenSSL and PowerShell in local environment.

---

## 🔑 Certificate Authority (CA)

### Generate Root CA Private Key
```bash
openssl genrsa -out myrootca.key 2048
```
- Creates a **2048-bit RSA private key** for the Root CA.

### Generate Root CA Certificate
```bash
openssl req -x509 -new -nodes -key myrootca.key -sha256 -days 365 -out myrootca.crt
```
- Creates a **self-signed Root CA certificate** valid for 365 days.

---

## 🔑 Server Certificate

### Generate Server Private Key & CSR
```bash
openssl genrsa -out myserver.key 2048
openssl req -new -key myserver.key -out myserver.csr -config server_csr.conf
```

Example `server_csr.conf`:
```ini
[ req ]
default_bits       = 2048
prompt             = no
default_md         = sha256
req_extensions     = req_ext
distinguished_name = dn

[ dn ]
C  = SG
ST = Singapore
L  = Singapore
O  = Burmese Stack
OU = IT-DEV
CN = myserver.local

[ req_ext ]
subjectAltName = @alt_names
extendedKeyUsage = serverAuth

[ alt_names ]
DNS.1 = myserver.local
IP.1  = 192.168.1.10
```

### Sign Server Certificate
```bash
openssl x509 -req -in myserver.csr -CA myrootca.crt -CAkey myrootca.key   -CAcreateserial -out myserver.crt -days 365 -sha256
```

Create chain file:
```bash
cat myserver.crt myrootca.crt > server_chain.crt
```

---

## 🔑 Client Certificate

### Generate Client Private Key & CSR
```bash
openssl genrsa -out myclient.key 2048
openssl req -new -key myclient.key -out myclient.csr -config client_csr.conf
```

`client_csr.conf` must include:
```ini
[ req_ext ]
extendedKeyUsage = clientAuth
```

### Sign Client Certificate
```bash
openssl x509 -req -in myclient.csr -CA myrootca.crt -CAkey myrootca.key   -CAcreateserial -out myclient.crt -days 365 -sha256
```

(For Windows clients, convert to PFX if needed:)
```bash
openssl pkcs12 -export -out myclient.pfx   -inkey myclient.key -in myclient.crt -certfile myrootca.crt
```

---

## 🔹 OpenSSL Test Server (MacOS)

`run_server.sh`
```bash
#!/bin/bash
trap "echo Stopping server...; exit 0" SIGINT SIGTERM
openssl s_server   -accept 4443   -cert myserver.crt   -key myserver.key   -CAfile myrootca.crt   -Verify 1
```

- **`-Verify 1`** → requires client cert.  
- Use `Ctrl+C` to stop the server.  

---

## 🔹 PowerShell Test Client (Windows)

`run_client.ps1`
```powershell
# Define server details
$ServerName = "192.168.69.1" # Replace with the actual server hostname
$Port = 4443 # Replace with the actual port if different

# Get the client certificate from the Personal store
# Replace 'MyClientCertSubject' with the subject or thumbprint of your client certificate
$ClientCertificate = Get-ChildItem Cert:\LocalMachine\My | Where-Object { $_.Thumbprint -like "f3e9e055236b615391305aae0b65f1cdd2b6a3ed" } | Select-Object -First 1

if (-not $ClientCertificate) {
    Write-Error "Client certificate not found. Ensure it's installed in the LocalMachine\My store."
    exit
}

# Create a TCP client and connect to the server
$TcpClient = New-Object System.Net.Sockets.TcpClient($ServerName, $Port)
$NetworkStream = $TcpClient.GetStream()

# Create an SslStream
$SslStream = New-Object System.Net.Security.SslStream($NetworkStream, $false)

try {
    # Create a collection for client certificates
    $ClientCertificates = New-Object System.Security.Cryptography.X509Certificates.X509CertificateCollection
    $ClientCertificates.Add($ClientCertificate)

    # AuthenticateAsClient for two-way SSL
    # The third parameter ($ClientCertificates) provides the client certificate(s)
    # The fourth parameter ($true) requires server certificate validation
    $SslStream.AuthenticateAsClient($ServerName, $ClientCertificates, [System.Security.Authentication.SslProtocols]::Tls12, $false)

    Write-Host "Two-way SSL authentication successful!"

    $Writer = New-Object System.IO.StreamWriter($SslStream)
    $Writer.AutoFlush = $true
    $Writer.WriteLine("Hello from client!")
    $Writer.Flush()

    # Read response
    $Reader = New-Object System.IO.StreamReader($SslStream)
    $Response = $Reader.ReadLine()
    Write-Output "Server response: $Response"

} catch {
    Write-Error "SSL authentication failed: $($_.Exception.Message)"
} finally {
    # Close the streams and client
    if ($Writer) { $Writer.close() }
    if ($Reader) { $Reader.close() }
    if ($SslStream) { $SslStream.Close() }
    if ($NetworkStream) { $NetworkStream.Close() }
    if ($TcpClient) { $TcpClient.Close() }
}
```

---

## 🔎 Common Issues & Fixes

| Error | Cause | Fix |
|-------|-------|-----|
| `unable to verify the first certificate` | Server not sending chain | Use `myserver.crt` (server + CA) |
| `self-signed certificate in certificate chain` | Root CA not trusted | Import `myrootca.crt` into Trusted Root CA store |
| `The remote certificate is invalid according to the validation procedure` | CN/SAN mismatch or EKU missing | Ensure SAN includes DNS/IP, EKU = serverAuth |
| `unexpected eof while reading` | Connection closed without TLS shutdown | Normal in TCP mode unless you implement message framing |


## ✅ Summary
- Generated a Root CA, server cert, and client cert using OpenSSL.  
- Configured OpenSSL `s_server` on MacOS and PowerShell client on Windows.  
- Fixed issues with CN/SAN, certificate chains, and validation errors.  
- Verified mutual TLS handshake succeeds with client + server cert validation.