#!/bin/bash

#Display menu options to the user
show_menu() {
    echo "========== FILE SYSTEM MONITOR TOOL =========="
    echo "1) Show disk usage"
    echo "2) List top 15 largest files in a directory"
    echo "3) Show files modified in last 24 hours"
    echo "4) Clean /tmp if size exceeds X MB"
    echo "5) Exit"
    echo "=============================================="
}

#Show filesystem disk usage
disk_usage() {
    df -h
}

#Show the largest files inside a chosen directory
largest_files() {
    read -p "Enter directory: " dir
    du -ah "$dir" 2>/dev/null | sort -hr | head -n 15   #size -> sort -> top 15
}

# List files modified in last 24 hours
recent_files() {
    read -p "Enter directory: " dir
    find "$dir" -mtime -1 -type f   #files modified within 1 day
}

#Clean /tmp folder if larger than user threshold
clean_temp() {
    read -p "Enter size threshold (MB): " size
    temp_size=$(du -sm /tmp | awk '{print $1}')   #get /tmp size in MB

    if (( temp_size > size )); then
        echo "Cleaning /tmp..."
        rm -rf /tmp/*   #remove everything inside /tmp
        echo "/tmp cleared."
    else
        echo "/tmp size is OK ($temp_size MB)"
    fi
}

#Main loop
while true; do
    show_menu
    read -p "Select option: " option

    case $option in
        1) disk_usage ;;
        2) largest_files ;;
        3) recent_files ;;
        4) clean_temp ;;
        5) exit ;;
        *) echo "Invalid option" ;;
    esac
done
