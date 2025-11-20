#!/bin/bash

BASHPATH=/opt/scripts/changecos
ZMBOX=/opt/zimbra/bin/zmmailbox
DOMAIN_FILE="$BASHPATH/tmp/domain_input.txt"
BULAN_FILE="$BASHPATH/tmp/bulan_input.txt"
TAHUN_FILE="$BASHPATH/tmp/tahun_input.txt"
COS_FILE="$BASHPATH/tmp/cos_input.txt"

# Cek apakah dialog sudah terinstall
if ! command -v dialog &> /dev/null; then
  echo "dialog is not installed. Please install it and run the script again."
  exit 1
fi

# Function untuk menangani Cancel
handle_cancel() {
  echo "Input dibatalkan oleh pengguna. Keluar dari script."
  exit 1
}

# Input domain
dialog --title "Input Domain" --inputbox "Masukkan domain email:" 8 60 2> "$DOMAIN_FILE"
[[ $? -ne 0 ]] && handle_cancel
domain=$(cat "$DOMAIN_FILE")
rm -f "$DOMAIN_FILE"

# Input bulan
dialog --title "Input Bulan" --inputbox "Masukkan bulan (MM):" 8 60 2> "$BULAN_FILE"
[[ $? -ne 0 ]] && handle_cancel
bulan=$(cat "$BULAN_FILE")
rm -f "$BULAN_FILE"

# Input tahun
dialog --title "Input Tahun" --inputbox "Masukkan tahun (YYYY):" 8 60 2> "$TAHUN_FILE"
[[ $? -ne 0 ]] && handle_cancel
tahun=$(cat "$TAHUN_FILE")
rm -f "$TAHUN_FILE"

# Input COS
dialog --title "Input COS" --inputbox "Masukkan nama COS baru:" 8 60 2> "$COS_FILE"
[[ $? -ne 0 ]] && handle_cancel
cos=$(cat "$COS_FILE")
rm -f "$COS_FILE"

echo "Nama,Status,Tanggal Pembuatan"
> $BASHPATH/tmp/list.txt        # Mengosongkan list.txt sebelum menulis ulang
> $BASHPATH/tmp/low_quota.txt   # Mengosongkan low_quota.txt sebelum menulis ulang

# Mengambil daftar akun dan memproses tanggal pembuatan
su - zimbra -c "zmaccts | grep $domain" | awk '{print $1, $2, $3}' | while read email status date_create; do

    # Pastikan hanya akun dengan format email yang valid
    if ! [[ "$email" =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
        continue  # Lewati jika bukan email
    fi

    # Pisahkan MM/DD/YY menjadi variabel terpisah dan konversi ke desimal
    mm=$((10#$(echo $date_create | cut -d'/' -f1)))
    dd=$((10#$(echo $date_create | cut -d'/' -f2)))
    yy=$(echo $date_create | cut -d'/' -f3)

    # Koreksi tahun (asumsi: tahun 00-99 ada di abad 2000)
    if [[ $yy -ge 50 ]]; then
        year="19$yy"  # Jika >= 50, anggap tahun 1900-an
    else
        year="20$yy"  # Jika < 50, anggap tahun 2000-an
    fi

    # Format ulang ke YYYYMMDD
    date_create_fmt="${year}$(printf "%02d" $mm)$(printf "%02d" $dd)"
    filter_date="${tahun}$(printf "%02d" $bulan)01"  # Format YYYYMM01

    # Filter hanya akun yang dibuat sebelum tanggal input pengguna
    if [[ $date_create_fmt -lt $filter_date ]]; then
        output="$email,$status,$date_create"
        echo "$email" >> $BASHPATH/tmp/list.txt  # Simpan nama (email) ke list.txt

        if [ -n "$1" ]; then
            echo "$output" | grep "$1"
        else
            echo "$output"
        fi
    fi
done

# Menampilkan progress saat mengambil ukuran mailbox
total_accounts=$(wc -l < $BASHPATH/tmp/list.txt)
current_progress=0

{
while read account; do
    mbox_size=$(su - zimbra -c "$ZMBOX -z -m $account gms")
    echo "Mailbox size of $account = $mbox_size"

    # Konversi ukuran ke bytes untuk filtering
    size_value=$(echo $mbox_size | awk '{print $1}')
    size_unit=$(echo $mbox_size | awk '{print $2}')

    # Pastikan size_value tidak kosong sebelum konversi
    if [[ -z "$size_value" ]]; then
        continue
    fi

    case "$size_unit" in
        "B")   size_bytes=$((size_value)) ;;
        "KB")  size_bytes=$(echo "$size_value * 1024" | bc) ;;
        "MB")  size_bytes=$(echo "$size_value * 1024 * 1024" | bc) ;;
        "GB")  size_bytes=$(echo "$size_value * 1024 * 1024 * 1024" | bc) ;;
        *)     size_bytes=0 ;;  # Jika tidak terdeteksi, anggap 0
    esac

    # Jika ukuran mailbox kurang dari 1 GB
    if (( $(echo "$size_bytes < 1073741824" | bc -l) )); then
        echo "$account" >> $BASHPATH/tmp/low_quota.txt
    fi

    ((current_progress++))
    percent=$(( (current_progress * 100) / total_accounts ))

    # Update progress bar
    echo $percent
    sleep 0.1  # Tambahkan delay untuk memperhalus visualisasi

done < $BASHPATH/tmp/list.txt
} | dialog --gauge "Mengambil ukuran mailbox..." 8 50 0


# Progress Bar saat perubahan COS
if [[ -s $BASHPATH/tmp/low_quota.txt ]]; then
    total_changes=$(wc -l < $BASHPATH/tmp/low_quota.txt)
    current_progress=0

    {
        while read low_account; do
            echo "Mengubah COS untuk akun: $low_account ke $cos..."
            su - zimbra -c "zmprov setAccountCos $low_account $cos"
            echo "✅ Berhasil mengubah COS untuk $low_account"

            ((current_progress++))
            percent=$(( (current_progress * 100) / total_changes ))

            # Update progress bar
            echo $percent
            sleep 0.1  # Tambahkan delay untuk visualisasi

        done < $BASHPATH/tmp/low_quota.txt
    } | dialog --gauge "Mengubah COS akun..." 8 50 0
else
    dialog --msgbox "Tidak ada akun dengan kuota di bawah 1GB yang perlu diubah COS-nya." 8 50
fi

# Send the log
echo "Sending log!"
php-cgi -q $BASHPATH/mailersend.php "file_attach=$BASHPATH/tmp/low_quota.txt"

echo "Nama,Status,Tanggal Pembuatan"
> $BASHPATH/tmp/list.txt        # Mengosongkan list.txt sebelum menulis ulang
> $BASHPATH/tmp/low_quota.txt   # Mengosongkan low_quota.txt sebelum menulis ulang

dialog --msgbox "Perubahan COS telah selesai" 8 50
