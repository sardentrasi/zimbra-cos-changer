# Zimbra Bulk COS Changer

A Bash utility for Zimbra Collaboration Suite that automates the process of changing the **Class of Service (COS)** for email accounts based on their **creation date** and **mailbox size**.

This script is designed for administrators who need to downgrade or migrate "old but low-usage" accounts to a different COS (e.g., moving old accounts using less than 1GB to a "Basic" or "Archive" COS).

## 🚀 Features

* **Interactive UI:** Uses `dialog` to guide the administrator through inputs (Domain, Date Threshold, Target COS).
* **Smart Filtering:**
    * Filters by **Account Creation Date** (targets accounts older than a specific date).
    * Filters by **Mailbox Size** (targets accounts smaller than 1GB).
* **Visual Feedback:** Displays progress bars for fetching mailbox sizes and applying COS changes.
* **Safety Checks:** Validates email formats and confirms execution steps.
* **Reporting:** Generates logs and triggers a PHP mailer script (customizable) to send the results.

## 📋 Prerequisites

To run this script, your system must meet the following requirements:

1.  **Zimbra Collaboration Suite** (ZCS) installed.
2.  **Root Access:** The script runs `su - zimbra` commands and requires root privileges.
3.  **Dependencies:**
    * `bash`
    * `dialog` (for the TUI)
    * `bc` (for floating-point arithmetic/size calculation)
    * `php-cgi` or `php-cli` (for the emailing function)

### Installing Dependencies (Ubuntu/Debian)
```bash
apt-get update
apt-get install dialog bc php-cli
```

## ⚙️ Installation & Setup
1. **Create the directory structure**: The script currently defaults to a specific path. You must create this path or edit the `BASHPATH` variable in the script.
```bash
mkdir -p /opt/scripts/changecos/tmp
```
2. **Download the script:** Place changecos.sh into /opt/scripts/changecos/.
3. **Set Permissions:** Make the script executable.
```bash
chmod +x /opt/scripts/changecos/changecos.sh
```
4. **The Mailer Script `(mailersend.php)`:** The script attempts to execute a PHP file to email the logs at the end. Ensure you have a `mailersend.php` in the directory, or comment out the following line in `changecos.sh` if you don't need email alerts:
```bash
# php-cgi -q $BASHPATH/mailersend.php ...
```

## 📖 Usage
Run the script as root:
```bash
./changecos.sh
```
**Workflow:**
1. **Input Domain:** Enter the email domain you wish to scan (e.g., example.com).
2. **Input Date:** Enter the Month and Year. The script will look for accounts created before this date.
3. **Input Target COS:** Enter the exact name of the Class of Service you want to move these accounts to.
4. **Processing:**
 * The script lists all accounts.
 * It filters out accounts created after your input date.
 * It checks the size of the remaining accounts.
 * **Constraint:** If the account is under 1GB, it is added to the queue.

5. **Execution:** The COS is applied to the filtered list.

## ⚠️ Disclaimer
* **Production Safety:** This script modifies live user accounts. Always test on a single account or a test environment before running a bulk operation.
* **Hardcoded Logic:** Currently, the script uses a hardcoded limit of 1GB (1073741824 bytes). Modify the size_bytes comparison in the script if you need a different threshold.

## 🤝 Contributing
Feel free to fork this repository and submit pull requests. Ideas for improvement:
* Make the "1GB" size limit a user input variable.
* Remove the hardcoded `/opt/scripts/` path dependency.
* Add a "Dry Run" mode to see affected accounts without applying changes.

## 📝 License

