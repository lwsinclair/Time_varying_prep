/* Time-varying comorbidity roll-up (from time_varying__prep_02282026.sas).
   Pipeline: simulate a cohort and its raw diagnosis claims, lay down a
   per-patient 90-day interval shell, assign each claim to an interval, then
   carry comorbidity flags forward within each patient and collapse to one
   row per (patient, interval). The MERGE + BY + RETAIN + FIRST./LAST. idiom
   is the analytic heart of the project. */

/* Dataset 1: synthetic cohort */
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

/* Dataset 2: raw diagnosis claims with comorbidity flags */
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
proc sort data=raw_claims; by patid adate; run;

/* Master 90-day interval shell */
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

/* Assign each claim to its 90-day interval */
data raw_int;
    set raw_claims;
    interval = floor((adate - cohort_entry_dt)/90);
run;
proc sort data=raw_int; by patid interval adate; run;

/* Carry comorbidity flags forward within patient; one row per interval */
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
    keep patid interval HTN RA CV CKD HIV;
run;

proc print data=raw_long(obs=15);
    title "Per-interval comorbidity flags (carried-forward roll-up)";
run;

proc freq data=raw_long;
    tables HTN CV CKD / nocum;
    title "Comorbidity prevalence across patient-intervals";
run;
