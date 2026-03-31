#!/bin/bash

CFG="Zee_dumper_MINIAOD_MC_cfg_time_check.py"
NITER=5
NEVT=10000

LOGFILE="timing_log.txt"

OUT1="electron_file_DY.root"
OUT2="electrom_file_after_DRN_DY.root"

# reset log file
echo "CMSRun Timing Study" > $LOGFILE
echo "========================================" >> $LOGFILE

TOTAL_USR=0

for iter in $(seq 1 $NITER); do
    echo "========================================" | tee -a $LOGFILE
    echo "Iteration $iter" | tee -a $LOGFILE
    echo "========================================" | tee -a $LOGFILE

    # run and capture timing
    TIME_OUTPUT=$( (time cmsRun $CFG) 2>&1 )

    echo "$TIME_OUTPUT" >> $LOGFILE

    # extract user time (format: user XmYs OR X.Ys)
    USR_TIME=$(echo "$TIME_OUTPUT" | grep user | awk '{print $2}')

    # convert to seconds
    if [[ $USR_TIME == *m* ]]; then
        MIN=$(echo $USR_TIME | cut -d'm' -f1)
        SEC=$(echo $USR_TIME | cut -d'm' -f2 | sed 's/s//')
        USR_SEC=$(echo "$MIN*60 + $SEC" | bc)
    else
        USR_SEC=$(echo $USR_TIME | sed 's/s//')
    fi

    echo "User time (sec): $USR_SEC" | tee -a $LOGFILE

    TIME_PER_EVENT=$(echo "scale=6; $USR_SEC / $NEVT" | bc)

    echo "Time/event: $TIME_PER_EVENT sec" | tee -a $LOGFILE

    TOTAL_USR=$(echo "$TOTAL_USR + $USR_SEC" | bc)

    # delete outputs except last iteration
    if [ "$iter" -lt "$NITER" ]; then
        rm -f "$OUT1" "$OUT2"
        echo "Deleted output files" >> $LOGFILE
    else
        echo "Keeping output files from final iteration" >> $LOGFILE
    fi
done

# final averages
AVG_USR=$(echo "scale=6; $TOTAL_USR / $NITER" | bc)
AVG_PER_EVENT=$(echo "scale=6; $AVG_USR / $NEVT" | bc)

echo "========================================" | tee -a $LOGFILE
echo "Final Averages" | tee -a $LOGFILE
echo "========================================" | tee -a $LOGFILE

echo "Average user time: $AVG_USR sec" | tee -a $LOGFILE
echo "Average time/event: $AVG_PER_EVENT sec" | tee -a $LOGFILE