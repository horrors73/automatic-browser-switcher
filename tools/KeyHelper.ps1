# Shared by the signing tools. Needs PowerShell 7.
Add-Type -TypeDefinition @'
using System.Security.Cryptography;
public static class SigningKey {
    // A private key is stored encrypted with its passphrase.
    public static byte[] Export(RSA rsa, string passphrase) {
        return rsa.ExportEncryptedPkcs8PrivateKey(passphrase,
            new PbeParameters(PbeEncryptionAlgorithm.Aes256Cbc, HashAlgorithmName.SHA256, 600000));
    }
    public static RSA Import(byte[] data, string passphrase) {
        RSA rsa = RSA.Create();
        int read;
        rsa.ImportEncryptedPkcs8PrivateKey(passphrase, data, out read);
        return rsa;
    }
}
'@

function ConvertTo-Plain([securestring]$Secure) { [Net.NetworkCredential]::new('', $Secure).Password }

# What is signed: the version together with the file's fingerprint, so that a signature
# for one release cannot be reused to present an older file as a newer version.
function Get-SignedMessage([string]$Version, [string]$Sha256) {
    [Text.Encoding]::UTF8.GetBytes("AutomaticBrowserSwitcher`n$([version]$Version)`n$($Sha256.ToLower())")
}
