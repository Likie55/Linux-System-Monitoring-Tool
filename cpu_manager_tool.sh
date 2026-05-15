#!/bin/bash

# =============================================================================
# CONFIGURATION
# =============================================================================
DEFAULT_DURATION=60
DEFAULT_THRESHOLD=90
LOG_FILE="cpu_usage_log.txt"

# =============================================================================
# FUNCTION: display_cpu_usage
# =============================================================================
# Display the current CPU usage percentage using top or mpstat
display_cpu_usage() {
    echo "=== CURRENT CPU USAGE ==="
    
    # Method 1: Try using mpstat first
    if command -v mpstat &> /dev/null; then
        echo "Using mpstat:"
        mpstat 1 1 | awk '/Average:/ {printf "CPU Usage: %.2f%%\n", 100 - $12}'
    
    # Method 2: Fallback to top command
    elif command -v top &> /dev/null; then
        echo "Using top:"
        top -bn1 | grep "Cpu(s)" | awk '{printf "CPU Usage: %.2f%%\n", 100 - $8}'
    
    # Method 3: Final fallback to /proc/stat
    else
        echo "Using /proc/stat:"
        grep 'cpu ' /proc/stat | awk '{
            total = $2 + $3 + $4 + $5 + $6 + $7 + $8
            idle = $5
            used = total - idle
            usage = (used * 100) / total
            printf "CPU Usage: %.2f%%\n", usage
        }'
    fi
    
    # Show top processes using CPU
    echo -e "\n=== TOP 5 CPU PROCESSES ==="
    if command -v top &> /dev/null; then
        top -bn1 -o %CPU | head -12 | tail -6
    else
        ps aux --sort=-%cpu | head -6
    fi
}

# =============================================================================
# FUNCTION: track_cpu_usage
# =============================================================================
# Track CPU usage over a specific period and log the data
track_cpu_usage() {
    echo "=== CPU USAGE TRACKING ==="
    
    read -p "Enter tracking duration in seconds (default: $DEFAULT_DURATION): " duration
    duration=${duration:-$DEFAULT_DURATION}
    
    # Validate input
    if ! [[ "$duration" =~ ^[0-9]+$ ]] || [ "$duration" -lt 1 ]; then
        echo "ERROR: Please enter a valid positive number."
        return 1
    fi
    
    read -p "Enter sampling interval in seconds (default: 5): " interval
    interval=${interval:-5}
    
    echo "Tracking CPU usage for $duration seconds (sampling every $interval seconds)"
    echo "Log file: $LOG_FILE"
    echo "---------------------------"
    
    # Initialize log file
    echo "=== CPU USAGE TRACKING LOG ===" > "$LOG_FILE"
    echo "Start Time: $(date)" >> "$LOG_FILE"
    echo "Duration: $duration seconds" >> "$LOG_FILE"
    echo "Interval: $interval seconds" >> "$LOG_FILE"
    echo "==============================" >> "$LOG_FILE"
    
    start_time=$(date +%s)
    end_time=$((start_time + duration))
    sample_count=0
    
    while [ $(date +%s) -lt $end_time ]; do
        sample_count=$((sample_count + 1))
        current_time=$(date '+%Y-%m-%d %H:%M:%S')
        elapsed=$(( $(date +%s) - start_time ))
        
        # Get CPU usage using available method
        if command -v mpstat &> /dev/null; then
            cpu_usage=$(mpstat 1 1 | awk '/Average:/ {printf "%.2f", 100 - $12}')
        elif command -v top &> /dev/null; then
            cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{printf "%.2f", 100 - $8}')
        else
            cpu_usage=$(grep 'cpu ' /proc/stat | awk '{
                total = $2 + $3 + $4 + $5 + $6 + $7 + $8
                idle = $5
                used = total - idle
                printf "%.2f", (used * 100) / total
            }')
        fi
        
        # Log and display
        log_entry="Sample $sample_count | Time: $current_time | Elapsed: ${elapsed}s | CPU: ${cpu_usage}%"
        echo "$log_entry" >> "$LOG_FILE"
        echo "$log_entry"
        
        # Sleep for interval (minus the 1 second used by mpstat/top)
        sleep_time=$((interval - 1))
        if [ $sleep_time -gt 0 ]; then
            sleep $sleep_time
        fi
    done
    
    echo "=== TRACKING COMPLETED ===" >> "$LOG_FILE"
    echo "End Time: $(date)" >> "$LOG_FILE"
    echo "Total Samples: $sample_count" >> "$LOG_FILE"
    
    echo -e "\nTracking completed. $sample_count samples saved to $LOG_FILE"
}

# =============================================================================
# FUNCTION: set_cpu_affinity
# =============================================================================
# Allow users to set CPU affinity for a specific process
set_cpu_affinity() {
    echo "=== SET CPU AFFINITY ==="
    
    # Get process ID
    read -p "Enter Process ID (PID): " pid
    
    # Validate process exists
    if ! ps -p "$pid" &> /dev/null; then
        echo "ERROR: Process with PID $pid does not exist."
        return 1
    fi
    
    # Show process info
    echo "Process Info:"
    ps -p "$pid" -o pid,user,comm,cmd
    
    # Get available CPUs
    if command -v nproc &> /dev/null; then
        cpu_count=$(nproc)
        echo -e "\nAvailable CPUs: 0-$((cpu_count-1))"
    fi
    
    # Get CPU affinity mask
    read -p "Enter CPU cores (e.g., 0,1,3 or 0-2): " cores
    
    # Validate taskset command exists
    if ! command -v taskset &> /dev/null; then
        echo "ERROR: taskset command not found."
        echo "Install with: sudo apt install util-linux"
        return 1
    fi
    
    # Show current affinity
    current_affinity=$(taskset -p "$pid" 2>/dev/null | cut -d: -f2 | xargs)
    echo "Current CPU affinity: $current_affinity"
    
    # Set new affinity
    if taskset -pc "$cores" "$pid" &> /dev/null; then
        new_affinity=$(taskset -p "$pid" 2>/dev/null | cut -d: -f2 | xargs)
        echo "SUCCESS: CPU affinity set for PID $pid"
        echo "New CPU affinity: $new_affinity"
        echo "Cores assigned: $cores"
    else
        echo "ERROR: Failed to set CPU affinity."
        echo "Check if you have sufficient permissions."
        return 1
    fi
}

# =============================================================================
# FUNCTION: monitor_cpu_alerts
# =============================================================================
# Generate alert if CPU usage exceeds a certain threshold
monitor_cpu_alerts() {
    echo "=== CPU USAGE ALERT MONITOR ==="
    
    read -p "Enter CPU usage threshold % (default: $DEFAULT_THRESHOLD): " threshold
    threshold=${threshold:-$DEFAULT_THRESHOLD}
    
    read -p "Enter check interval in seconds (default: 10): " interval
    interval=${interval:-10}
    
    echo "Monitoring CPU usage with threshold: ${threshold}%"
    echo "Check interval: ${interval} seconds"
    echo "Press Ctrl+C to stop monitoring"
    echo "---------------------------"
    
    alert_count=0
    
    while true; do
        current_time=$(date '+%Y-%m-%d %H:%M:%S')
        
        # Get CPU usage
        if command -v mpstat &> /dev/null; then
            cpu_usage=$(mpstat 1 1 | awk '/Average:/ {printf "%.2f", 100 - $12}')
        elif command -v top &> /dev/null; then
            cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{printf "%.2f", 100 - $8}')
        else
            cpu_usage=$(grep 'cpu ' /proc/stat | awk '{
                total = $2 + $3 + $4 + $5 + $6 + $7 + $8
                idle = $5
                used = total - idle
                printf "%.2f", (used * 100) / total
            }')
        fi
        
        # Check threshold using bc for floating point comparison
        if command -v bc &> /dev/null; then
            exceeds_threshold=$(echo "$cpu_usage > $threshold" | bc -l)
        else
            # Basic integer comparison fallback
            cpu_int=$(printf "%.0f" "$cpu_usage")
            threshold_int=$(printf "%.0f" "$threshold")
            [ "$cpu_int" -gt "$threshold_int" ] && exceeds_threshold=1 || exceeds_threshold=0
        fi
        
        if [ "$exceeds_threshold" -eq 1 ]; then
            alert_count=$((alert_count + 1))
            echo "ALERT #$alert_count [$current_time] CPU usage exceeded threshold: ${cpu_usage}% > ${threshold}%"
            
            # Show top processes during alert
            echo "Top CPU processes during alert:"
            if command -v top &> /dev/null; then
                top -bn1 -o %CPU | head -10
            else
                ps aux --sort=-%cpu | head -5
            fi
            echo "----------------------------------------"
        else
            echo "[$current_time] CPU usage: ${cpu_usage}% (OK)"
        fi
        
        sleep "$interval"
    done
}

# =============================================================================
# FUNCTION: show_cpu_info
# =============================================================================
# Display CPU information
show_cpu_info() {
    echo "=== CPU INFORMATION ==="
    
    # Basic CPU info
    if [ -f /proc/cpuinfo ]; then
        echo "CPU Model: $(grep "model name" /proc/cpuinfo | head -1 | cut -d: -f2 | xargs)"
        echo "CPU Cores: $(grep -c "^processor" /proc/cpuinfo)"
    fi
    
    # Using top for load average
    if command -v top &> /dev/null; then
        echo -e "\nLoad Average:"
        top -bn1 | head -1
    fi
    
    # Using mpstat for per-core stats if available
    if command -v mpstat &> /dev/null; then
        echo -e "\nPer-Core Statistics:"
        mpstat -P ALL 1 1 | grep -v "CPU" | grep -v "Average"
    fi
}

# =============================================================================
# MAIN MENU
# =============================================================================
while true; do
    echo
    echo "========================================"
    echo "        CPU MANAGER TOOL"
    echo "========================================"
    echo "1. Display current CPU usage percentage"
    echo "2. Track CPU usage over time and log data"
    echo "3. Set CPU affinity for specific process"
    echo "4. Monitor CPU usage with alerts"
    echo "5. Show CPU information"
    echo "6. Exit"
    echo "========================================"
    read -p "Select option [1-6]: " choice
    
    case $choice in
        1)
            display_cpu_usage
            ;;
        2)
            track_cpu_usage
            ;;
        3)
            set_cpu_affinity
            ;;
        4)
            monitor_cpu_alerts
            ;;
        5)
            show_cpu_info
            ;;
        6)
            echo "Exiting CPU Manager Tool. Goodbye!"
            exit 0
            ;;
        *)
            echo "ERROR: Invalid option. Please choose 1-6."
            ;;
    esac
    
    echo
    read -p "Press Enter to continue..."
done