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