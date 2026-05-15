#!/bin/bash

#Function used to list processes currently running on the system
list_processes() {
echo 
echo "----Currently Running Processes----"
top -n 1 #Take a screenshot of a list of currently running processes
echo "-----------------------------------"
echo
}

#Function used to kill a process specified by the user
kill_processes() {
echo 
echo "----Process Killing----" 
read -p "Enter the processes PID you wish to kill: " process_id #user enters the process id
if kill -9 "$process_id" 2>/dev/null; then #attempts to kill specified process, doesnt show error message
	echo "Process $process_id terminated." #if successful, message is printed to terminal
else 
	echo "Failed to terminate process $process_id." #if failure, message is printed to the terminal
fi
echo "-----------------------"
echo
}

#Process used to find specific processes run by a specified user
find_user_process() { 
echo 
echo "----User Process Finder----"
read -p "Enter username: " username #reads the username from the user
ps -u "$username" #searches for processes run by a specific user
echo "---------------------------"
echo
}

#Process that lists the top 5 CPU and Memory using processes
top_processes() { 
echo 
echo "----Top 5 CPU and Memory Consuming Processes----" 
echo
echo "---CPU---"
ps aux --sort=-%cpu | head -n 6 #sorts for the top 5 most CPU using processes
echo "---------" 
echo 
echo "-----Memory----"
ps aux --sort=-%mem | head -n 6 #sorts for the top 5 most Memory using processes 
echo "---------------" 
echo
}

#Process Status Check logs
logfile="process_log.txt" #Defines Variable logfile to store name of log file 
( 
	while true; do #starts infinite loop 
		echo "$(date) -> " >> "$logfile" #Adds time stamp to the log file and at the start of each entry
		ps aux >> "$logfile" #Takes screenshot of all active processes and there statuses and appends them to the logfile
		sleep 60 #script sleeps for 60 seconds 
	done #End of loop
) & #makes this process run in the background and generate logs 


#GUI
while true; do 
echo 
echo "--------------------"
echo "Process Monitor Tool by Luke Fountain, Yamato Dowe, Cobyn Brading"
echo "--------------------"
echo "(1) List all Currently Running processes (PID, User, CPU/MEM usage)"
echo "(2) To Kill a Process Given its PID" 
echo "(3) To Display Processes Running by specific user"
echo "(4) Show top 5 processes consuming the most CPU and Memory"
echo "(5) Exit Script" 
read -p "Select an Option [1-5]: " choice 

#User choices 
case $choice in 
1) list_processes ;; 
2) kill_processes ;; 
3) find_user_process ;; 
4) top_processes ;; 
5) echo "bye..."; exit 0 ;; 
*) echo "Invalid option." ;; 
esac
echo 
done