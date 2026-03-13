# Recon Automation Tool

Project ini adalah script Bash untuk otomatisasi reconnaissance.

## Tools
- subfinder
- httpx
- anew

## Alur
1. Membaca domain dari `input/domains.txt`
2. Menjalankan subfinder
3. Menghapus duplikasi dengan anew
4. Mengecek host hidup dengan httpx
5. Menyimpan hasil ke output
6. Menyimpan log ke logs

## Cara Menjalankan
```bash
chmod +x recon-auto.sh
./recon-auto.sh
