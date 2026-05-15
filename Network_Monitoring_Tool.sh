#!/bin/bash

#Display IP addresses and Status of Active Network Interfaces
show_interface() {
echo
echo "----Active Network Interfaces ----"
echo 
echo "Interface--------State--------IP address" #
ip -brief addr show up #displays the ip, status, and name of interfaces on linux machine
echo "----------------------------------"
} 


show_bandwidth() {
echo
echo "----BandWidth Usage----"
awk 'NR>2{printf "%s: RX %.2f MB | TX %.2f MB\n", $1, $2/1024/1024, $10/1024/1024}' /proc/net/dev 
#uses NR>2 to skip the first two lines in the /proc/net/dev file 
#uses awk to extract the interface name, received bytes and transmitted bytes for interfaces 
#converts the received bytes and transmitted bytes into MB
echo "-----------------------"
}

connection_monitor() {
echo
read -p "Enter IP address you want to monitor: " monitored_ip #prompts user to enter ip address 
echo "----Monitoring Connections from $monitored_ip----" 
while true; do #loops until false
if ss -tuna | awk {'print $6}' | grep -qw "$monitored_ip"; then 
	echo "[ALERT!!!!!!!!!!!!] Connection detected from $monitored_ip at $(date)" | tee -a "$logfile" 
else echo "$monitored_ip is not connected to network and machine" 
#uses ss -tuna to display all active network connections, including local and peer address 
#uses awk to extract and store the peer addresses column in $6 
#compares extracted peer addresses against user entered address, generates alert depending on result
fi 
sleep 5 #script sleeps for 5 seconds before checking if the ip has connected to the machine 
done
}  


#Process Status Check logs
logfile="Network_traffic_log.txt" #Defines Variable logfile to store name of log file 
( 
	while true; do #starts infinite loop 
		echo "$(date) -> " >> "$logfile" #Adds time stamp to the log file and at the start of each entry
		cat /proc/net/dev >> "$logfile"
		sleep 60 #script sleeps for 60 seconds 
	done #End of loop
) & #allows this process to generate logs in the background



while true; do 
echo 
echo "--------------------"
echo "Network Monitor Tool by Luke Fountain, Yamato Dowe, Cobyn Brading"
echo "--------------------"
echo "(1) To Display Active Interfaces (IP and status)"
echo "(2) To Display Bandwidth usage for each interface" 
echo "(3) To Monitor Connections and Alert for specified IP"
echo "(4) Exit Script" 
read -p "Select an Option [1-4]: " choice 

case $choice in 
1) show_interface ;; 
2) show_bandwidth ;; 
3) connection_monitor ;; 
4) echo "bye..."; exit 0 ;; 
*) echo "Invalid option." ;; 
esac
echo 
done