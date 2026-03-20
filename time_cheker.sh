#!/bin/bash

CFG="Zee_dumper_MINIAOD_MC_cfg_time_check.py"
FILELIST="filelist_run2.txt"

NITER=3

TOTAL_TIME_ALL=0
TOTAL_EVENTS_ALL=0

for iter in $(seq 1 $NITER); do
    echo "========================================"
    echo "Starting full iteration $iter"
    echo "========================================"

    ITER_TIME=0
    ITER_EVENTS=0

    file_idx=0

    while read -r file; do

        echo "Processing file: $file"

        BASENAME=$(basename "$file")

        OUT1="$BASENAME"
        OUT2="electrom_file_after_DRN.root"

        mkdir -p logs/iter_${iter}

        LOGFILE="logs/iter_${iter}/log_${file_idx}.txt"
        TIMEFILE="logs/iter_${iter}/time_${file_idx}.txt"

        # ---- Run cmsRun with timing ----
        /usr/bin/time -f "%U" -o "$TIMEFILE" \
            cmsRun $CFG inputFile="$file" > "$LOGFILE" 2>&1

        EXIT_CODE=$?

        # ---- Skip failed jobs ----
        if [ "$EXIT_CODE" -ne 0 ]; then
            echo "Skipping file (cmsRun exit code $EXIT_CODE)"
            echo "---- Last log lines ----"
            tail -n 10 "$LOGFILE"
            echo "------------------------"
            file_idx=$((file_idx + 1))
            continue
        fi

        # ---- Extract user time safely ----
        if [ -f "$TIMEFILE" ]; then
            USER_TIME_SEC=$(grep -Eo '[0-9]+(\.[0-9]+)?' "$TIMEFILE" | tail -n 1)
        else
            echo "Skipping file (missing time file)"
            file_idx=$((file_idx + 1))
            continue
        fi

        # Validate numeric
        if [[ -z "$USER_TIME_SEC" ]]; then
            echo "Skipping file (invalid time output)"
            file_idx=$((file_idx + 1))
            continue
        fi

        echo "User CPU seconds: $USER_TIME_SEC"

        # ---- Extract processed events ----
        if [ -f "$LOGFILE" ]; then
            VAL=$(grep "Begin processing the" "$LOGFILE" | tail -n 1 | awk '{gsub(/[^0-9]/,"",$4); print $4}')
            NEVT=$(( ${VAL:-0} + 9 ))
        else
            echo "Skipping file (missing log file)"
            file_idx=$((file_idx + 1))
            continue
        fi

        # ---- Accumulate ----
        ITER_TIME=$(echo "$ITER_TIME + $USER_TIME_SEC" | bc -l)
        ITER_EVENTS=$((ITER_EVENTS + NEVT))

        echo "Accumulated time: $ITER_TIME"

        # ---- Handle outputs ----
        OUTDIR="outputs_iter_${iter}"
        mkdir -p "$OUTDIR"

        mv "$OUT1" "$OUTDIR"/ 2>/dev/null
        mv "$OUT2" "$OUTDIR"/ 2>/dev/null

        if [ "$iter" -ne "$NITER" ]; then
            rm -f "$OUTDIR/$OUT1" "$OUTDIR/$OUT2"
        fi

        echo "-----------------------------------"

        file_idx=$((file_idx + 1))

    done < <(head -n 200 "$FILELIST")

    # ---- Iteration summary ----
    if [ "$ITER_EVENTS" -gt 0 ]; then
        TIME_PER_EVENT=$(echo "$ITER_TIME / $ITER_EVENTS" | bc -l)
    else
        TIME_PER_EVENT=0
    fi

    echo "----------------------------------------"
    echo "Iteration $iter summary:"
    echo "  Total user time (s): $ITER_TIME"
    echo "  Total events       : $ITER_EVENTS"
    echo "  Time/event (s)     : $TIME_PER_EVENT"
    echo "----------------------------------------"

    # ---- Global accumulate ----
    TOTAL_TIME_ALL=$(echo "$TOTAL_TIME_ALL + $ITER_TIME" | bc -l)
    TOTAL_EVENTS_ALL=$((TOTAL_EVENTS_ALL + ITER_EVENTS))

done

# ---- Final averages ----
AVG_TIME=$(echo "$TOTAL_TIME_ALL / $NITER" | bc -l)
AVG_EVENTS=$(echo "$TOTAL_EVENTS_ALL / $NITER" | bc -l)

if [ "$AVG_EVENTS" != "0" ]; then
    AVG_TIME_PER_EVENT=$(echo "$AVG_TIME / $AVG_EVENTS" | bc -l)
else
    AVG_TIME_PER_EVENT=0
fi

{
echo "========================================"
echo "FINAL AVERAGE OVER $NITER RUNS"
echo "========================================"
echo "Average user time (s): $AVG_TIME"
echo "Average events       : $AVG_EVENTS"
echo "Average time/event   : $AVG_TIME_PER_EVENT"
echo "========================================"
} | tee final_summary.txt