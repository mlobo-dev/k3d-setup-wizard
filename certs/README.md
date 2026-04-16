# 🔐 Certificate Import Instructions

## System Certificate
The CA certificate has been imported to the system certificate store.

## Browser Import Instructions

### Firefox
1. Open Firefox
2. Go to Settings → Privacy & Security
3. Scroll down to "Certificates" section
4. Click "View Certificates"
5. Go to "Authorities" tab
6. Click "Import"
7. Select: ./certs/ca.crt
8. Check "Trust this CA to identify websites"
9. Click "OK"

### Chrome/Chromium
Chrome will automatically use system certificates, so no manual import needed.

### Manual Import
- CA Certificate: ./certs/ca.crt
- Wildcard Certificate: ./certs/wildcard.crt
- Private Key: ./certs/ca.key (keep secure!)

## Certificate Details
- CA Root: K3D Setup Wizard
- Valid for: 10 years
- Wildcard Domain: *.apps.yourdomain.com
- Wildcard Valid for: 1 year
