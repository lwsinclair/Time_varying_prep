/* Sample dataset preparation */
/* Dataset 1 */
data cohort_baseline;
    call streaminit(111);
    format cohort_entry_dt fu_end_dt yymmdd10.;
    do patid = 1 to 50;
        cohort_entry_dt = '01Jan2016'd + rand("integer", 0, 2921); 
        max_fu_days = min(1095, '31Dec2024'd - cohort_entry_dt);
        fu_end_dt = cohort_entry_dt + rand("integer", 1, max_fu_days);
        output;
    end;
    drop max_fu_days;
run;


/* Dataset 2 */
/* Raw claims */
data raw_claims;
    call streaminit(222);
    set cohort_baseline;
    format adate yymmdd10.;   
    num_claims = rand("integer", 4, 15);
    do c = 1 to num_claims;
        adate = cohort_entry_dt + rand("integer", 0, (fu_end_dt - cohort_entry_dt));       
        HTN = rand("bernoulli", 0.20); 
        RA  = rand("bernoulli", 0.05);
        CV  = rand("bernoulli", 0.15);
        CKD = rand("bernoulli", 0.10);
        HIV = rand("bernoulli", 0.02);       
        output;
    end;
    keep patid cohort_entry_dt fu_end_dt adate HTN RA CV CKD HIV;
run;
proc sort data=raw_claims; 
	by patid adate; 
run;


/* Dataset 3 */
/* OCS claims (prescription dates + day supply) */
data ocs_claims;
    call streaminit(333);
    set cohort_baseline;
    format ocs_rx_date yymmdd10.;
    
    if rand("uniform") < 0.60 then do;
        num_rx = rand("integer", 1, 3);
        do r = 1 to num_rx;
            ocs_rx_date = cohort_entry_dt + rand("integer", 0, (fu_end_dt - cohort_entry_dt));
            /* Generate 30, 60, or 90 days supply */
            daysupply = 30 * rand("integer", 1, 3);
            output;
        end;
    end;
    keep patid cohort_entry_dt fu_end_dt ocs_rx_date daysupply;
run;
proc sort data=ocs_claims; by patid ocs_rx_date; run;


/* Time varying datasets preparation */
/* Transform datasets into 3-month intervals */
/* Create the master 90-day interval shell */
data shell;
    set cohort_baseline;
    total_intervals = ceil((fu_end_dt - cohort_entry_dt + 1) / 90);
    do interval = 0 to total_intervals;
        int_start_dt = cohort_entry_dt + (interval-1)*90;
        int_end_dt = min(cohort_entry_dt + interval*90 - 1, fu_end_dt);
        format int_start_dt int_end_dt yymmdd10.;
        output;
    end;
    drop total_intervals;
run;

/* Define interval for raw claims */
data raw_int;
    set raw_claims;
    interval = floor((adate - cohort_entry_dt)/90);
run;
proc sort data=raw_int; by patid interval adate; run;


data raw_long;
    merge shell raw_int;
    by patid interval;
    retain final_HTN final_RA final_CV final_CKD final_HIV;
    
    if first.patid then do;
        final_HTN=0; final_RA=0; final_CV=0; final_CKD=0; final_HIV=0;
    end;
    
    if HTN = 1 then final_HTN = 1;
    if RA  = 1 then final_RA  = 1;
    if CV  = 1 then final_CV  = 1;
    if CKD = 1 then final_CKD = 1;
    if HIV = 1 then final_HIV = 1;
    
    if last.interval then do;
        HTN = final_HTN; RA = final_RA; CV = final_CV; CKD = final_CKD; HIV = final_HIV;
        output;
    end;
    keep patid cohort_entry_dt fu_end_dt interval int_start_dt int_end_dt HTN RA CV CKD HIV;
run;

/* OCS episode mapping */
/* Build the continuous use episodes */
data ocs_episodes;
    set ocs_claims;
    by patid;
    retain ep_start ep_end;
    format ep_start ep_end yymmdd10.;
    
    rx_end = ocs_rx_date + daysupply; 

    if first.patid then do;
        ep_start = ocs_rx_date;
        ep_end = rx_end;
    end;
    else do;
        /* If gap is <= 60 days, continue the episode */
        if ocs_rx_date <= (ep_end + 60) then do;
            ep_end = max(ep_end, rx_end); 
        end;
        /* If gap > 60 days: output old episode and start a new one */
        else do;
            output; 
            ep_start = ocs_rx_date;
            ep_end = rx_end;
        end;
    end;
    if last.patid then output; 
    keep patid ep_start ep_end;
run;

/* Find overlapping intervals for each episodes */
proc sql;
    create table interval_ocs_flags as
    select distinct a.patid, a.interval, 1 as ocs_prescribed
    	from shell as a
    	inner join ocs_episodes as b
    on a.patid = b.patid
    	where b.ep_start <= a.int_end_dt 
    	and b.ep_end >= a.int_start_dt;
quit;

/* Merge the flags into the shell to create the final ocs_long */
data ocs_long;
    merge shell interval_ocs_flags;
    by patid interval;
    if ocs_prescribed = . then ocs_prescribed = 0;
    keep patid interval ocs_prescribed;
run;


/* Final */
/* Sort both datasets by patient and interval */
proc sort data=raw_long; 
    by patid interval; 
run;

proc sort data=ocs_long; 
    by patid interval; 
run;

/* Merge the two long format datasets */
data final_merged_long;
    merge raw_long ocs_long;
    by patid interval;
run;

