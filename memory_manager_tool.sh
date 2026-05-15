#!/bin/bash

# =============================================================================
# CONFIGURATION
# =============================================================================
DEFAULT_THRESHOLD=100  # 100MB free memory threshold
LOG_FILE="memory_usage_log.txt"

# =============================================================================
# FUNCTION: display_memory_usage
# =============================================================================
# Display current memory usage (total, used, free)
display_memory_usage() {
    echo "=== CURRENT MEMORY USAGE ==="
    
    # Method 1: Using free command (most user-friendly)
    if command -v free &> /dev/null; then
        echo "Using free command:"
        free -h
        echo ""
        
        # Show detailed breakdown
        free -m | awk '
            NR==2 {printf "Total RAM: %d MB\n", $2}
            NR==2 {printf "Used RAM: %d MB\n", $3}
            NR==2 {printf "Free RAM: %d MB\n", $4}
            NR==2 {printf "Available RAM: %d MB\n", $7}
        '
    else
        # Method 2: Using /proc/meminfo (fallback)
        echo "Using /proc/meminfo:"
        grep -E "MemTotal|MemFree|MemAvailable" /proc/meminfo | \
        awk '{printf "%-15s: %d MB\n", $1, $2/1024}'
    fi
    
    # Show swap usage
    echo -e "\n=== SWAP USAGE ==="
    if command -v free &> /dev/null; then
        free -h | grep Swap
    else
        grep -E "SwapTotal|SwapFree" /proc/meminfo | \
        awk '{printf "%-15s: %d MB\n", $1, $2/1024}'
    fi
}

# =============================================================================
# FUNCTION: list_memory_hog_processes
# =============================================================================
# List processes consuming more than a specified amount of memory
list_memory_hog_processes() {
    echo "=== MEMORY INTENSIVE PROCESSES ==="
    
    read -p "Enter minimum memory threshold in MB (default: 100): " threshold
    threshold=${threshold:-100}
    
    # Validate input
    if ! [[ "$threshold" =~ ^[0-9]+$ ]] || [ "$threshold" -lt 1 ]; then
        echo "ERROR: Please enter a valid positive number."
        return 1
    fi
    
    echo "Processes using more than ${threshold}MB of RAM:"
    echo "================================================"
    
    # List processes sorted by memory usage
    ps aux --sort=-%mem | awk -v threshold="$threshold" '
    NR==1 {
        printf "%-10s %-8s %-8s %-8s %s\n", "USER", "PID", "%MEM", "RSS(MB)", "COMMAND"
    }
    NR>1 {
        rss_mb = $6 / 1024
        if (rss_mb > threshold) {
            printf "%-10s %-8s %-8s %-8.1f %s\n", $1, $2, $4, rss_mb, $11
        }
    }' | head -20
    
    echo "================================================"
}

# =============================================================================
# FUNCTION: clear_memory_cache
# =============================================================================
# Clear cache and buffers to free up memory
clear_memory_cache() {
    echo "=== CLEAR MEMORY CACHE ==="
    
    # Show memory before clearing
    echo "Memory before clearing cache:"
    free -h
    
    echo -e "\nWARNING: This will clear pagecache, dentries, and inodes."
    echo "This operation requires root privileges."
    read -p "Do you want to continue? (y/N): " confirm
    
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        # Check if we have sudo privileges
        if [ "$EUID" -ne 0 ]; then
            echo "Requesting root privileges..."
            sudo bash -c '
                sync
                echo 3 > /proc/sys/vm/drop_caches
            '
            
            if [ $? -eq 0 ]; then
                echo "SUCCESS: Memory cache cleared successfully."
                
                # Show memory after clearing
                echo -e "\nMemory after clearing cache:"
                free -h
            else
                echo "ERROR: Failed to clear cache. Root privileges required."
                return 1
            fi
        else
            # Already running as root
            sync
            echo 3 > /proc/sys/vm/drop_caches
            echo "SUCCESS: Memory cache cleared successfully."
            
            # Show memory after clearing
            echo -e "\nMemory after clearing cache:"
            free -h
        fi
    else
        echo "Cache clearing cancelled."
    fi
}

# =============================================================================
# FUNCTION: monitor_memory_alerts
# =============================================================================
# Set alert for low available memory
monitor_memory_alerts() {
    echo "=== MEMORY USAGE ALERT MONITOR ==="
    
    read -p "Enter low memory threshold in MB (default: $DEFAULT_THRESHOLD): " threshold
    threshold=${threshold:-$DEFAULT_THRESHOLD}
    
    read -p "Enter check interval in seconds (default: 30): " interval
    interval=${interval:-30}
    
    echo "Monitoring memory with threshold: ${threshold}MB free memory"
    echo "Check interval: ${interval} seconds"
    echo "Press Ctrl+C to stop monitoring"
    echo "=================================="
    
    alert_count=0
    
    while true; do
        current_time=$(date '+%Y-%m-%d %H:%M:%S')
        
        # Get available memory in MB
        if command -v free &> /dev/null; then
            available_memory=$(free -m | awk 'NR==2 {print $7}')
        else
            available_memory=$(grep MemAvailable /proc/meminfo | awk '{print $2/1024}')
        fi
        
        # Check if available memory is below threshold
        if [ "$available_memory" -lt "$threshold" ]; then
            alert_count=$((alert_count + 1))
            echo "ALERT #$alert_count [$current_time] Low memory warning!"
            echo "Available memory: ${available_memory}MB < Threshold: ${threshold}MB"
            
            # Show memory status during alert
            echo -e "\nCurrent memory status:"
            if command -v free &> /dev/null; then
                free -h
            fi
            
            # Show top memory-consuming processes
            echo -e "\nTop memory-consuming processes:"
            ps aux --sort=-%mem | head -6 | awk '
                NR==1 {printf "%-10s %-8s %-8s %-8s %s\n", "USER", "PID", "%MEM", "RSS", "COMMAND"}
                NR>1 {printf "%-10s %-8s %-8s %-8s %s\n", $1, $2, $4, $6, $11}'
            
            echo "=================================="
        else
            echo "[$current_time] Available memory: ${available_memory}MB (OK)"
        fi
        
        sleep "$interval"
    done
}

# =============================================================================
# FUNCTION: track_memory_usage
# =============================================================================
# Track memory usage over time and log data
track_memory_usage() {
    echo "=== MEMORY USAGE TRACKING ==="
    
    read -p "Enter tracking duration in seconds (default: 300): " duration
    duration=${duration:-300}
    
    read -p "Enter sampling interval in seconds (default: 10): " interval
    interval=${interval:-10}
    
    # Validate inputs
    if ! [[ "$duration" =~ ^[0-9]+$ ]] || [ "$duration" -lt 1 ]; then
        echo "ERROR: Please enter a valid positive number for duration."
        return 1
    fi
    
    if ! [[ "$interval" =~ ^[0-9]+$ ]] || [ "$interval" -lt 1 ]; then
        echo "ERROR: Please enter a valid positive number for interval."
        return 1
    fi
    
    echo "Tracking memory usage for $duration seconds"
    echo "Sampling interval: $interval seconds"
    echo "Log file: $LOG_FILE"
    echo "=================================="
    
    # Initialize log file
    echo "=== MEMORY USAGE TRACKING LOG ===" > "$LOG_FILE"
    echo "Start Time: $(date)" >> "$LOG_FILE"
    echo "Duration: $duration seconds" >> "$LOG_FILE"
    echo "Interval: $interval seconds" >> "$LOG_FILE"
    echo "==================================" >> "$LOG_FILE"
    echo "Timestamp,Total_MB,Used_MB,Free_MB,Available_MB,Swap_Used_MB" >> "$LOG_FILE"
    
    start_time=$(date +%s)
    end_time=$((start_time + duration))
    sample_count=0
    
    while [ $(date +%s) -lt $end_time ]; do
        sample_count=$((sample_count + 1))
        current_time=$(date '+%Y-%m-%d %H:%M:%S')
        elapsed=$(( $(date +%s) - start_time ))
        
        # Get memory statistics
        if command -v free &> /dev/null; then
            read total used free available <<< $(free -m | awk 'NR==2 {print $2, $3, $4, $7}')
            swap_used=$(free -m | awk 'NR==3 {print $3}')
        else
            # Fallback to /proc/meminfo
            total=$(grep MemTotal /proc/meminfo | awk '{print $2/1024}')
            free=$(grep MemFree /proc/meminfo | awk '{print $2/1024}')
            available=$(grep MemAvailable /proc/meminfo | awk '{print $2/1024}')
            used=$((total - free))
            swap_used=$(grep SwapTotal /proc/meminfo | awk '{print $2/1024}')
        fi
        
        # Log to file
        echo "$current_time,$total,$used,$free,$available,$swap_used" >> "$LOG_FILE"
        
        # Display progress
        echo "Sample $sample_count | Time: $current_time | Elapsed: ${elapsed}s"
        echo "  Memory: Total=${total}MB, Used=${used}MB, Free=${free}MB, Available=${available}MB"
        
        sleep "$interval"
    done
    
    # Finalize log
    echo "==================================" >> "$LOG_FILE"
    echo "End Time: $(date)" >> "$LOG_FILE"
    echo "Total Samples: $sample_count" >> "$LOG_FILE"
    
    echo -e "\nTracking completed. $sample_count samples saved to $LOG_FILE"
}

# =============================================================================
# FUNCTION: show_detailed_memory_info
# =============================================================================
# Show detailed memory information from /proc/meminfo
show_detailed_memory_info() {
    echo "=== DETAILED MEMORY INFORMATION ==="
    
    if [ -f /proc/meminfo ]; then
        echo "Key memory statistics:"
        grep -E "MemTotal|MemFree|MemAvailable|Buffers|Cached|SwapTotal|SwapFree" /proc/meminfo | \
        while read line; do
            name=$(echo "$line" | awk '{print $1}')
            value=$(echo "$line" | awk '{print $2}')
            unit=$(echo "$line" | awk '{print $3}')
            printf "%-15s: %'d %s\n" "$name" "$value" "$unit"
        done
    else
        echo "ERROR: /proc/meminfo not available."
    fi
    
    # Show memory usage as percentage
    echo -e "\nMemory Usage Percentage:"
    if command -v free &> /dev/null; then
        free | awk '
        NR==2 {
            total = $2
            used = $3
            usage_percent = (used / total) * 100
            printf "RAM Usage: %.1f%% (%d MB used / %d MB total)\n", usage_percent, used, total
        }
        NR==3 && $2 > 0 {
            swap_used_percent = ($3 / $2) * 100
            printf "Swap Usage: %.1f%% (%d MB used / %d MB total)\n", swap_used_percent, $3, $2
        }'
    fi
}

# =============================================================================
# MAIN MENU
# =============================================================================
while true; do
    echo
    echo "========================================"
    echo "        MEMORY MANAGER TOOL"
    echo "========================================"
    echo "1. Display current memory usage"
    echo "2. List processes using high memory"
    echo "3. Clear memory cache and buffers"
    echo "4. Monitor memory with low-memory alerts"
    echo "5. Track memory usage over time"
    echo "6. Show detailed memory information"
    echo "7. Exit"
    echo "========================================"
    read -p "Select option [1-7]: " choice
    
    case $choice in
        1)
            display_memory_usage
            ;;
        2)
            list_memory_hog_processes
            ;;
        3)
            clear_memory_cache
            ;;
        4)
            monitor_memory_alerts
            ;;
        5)
            track_memory_usage
            ;;
        6)
            show_detailed_memory_info
            ;;
        7)
            echo "Exiting Memory Manager Tool. Goodbye!"
            exit 0
            ;;
        *)
            echo "ERROR: Invalid option. Please choose 1-7."
            ;;
    esac
    
    echo
    read -p "Press Enter to continue..."
done