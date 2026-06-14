/* Synthetic patient cohort generation (from time_varying__prep_02282026.sas,
   "Sample dataset preparation / Dataset 1"). Builds 50 patients with a
   random cohort-entry date in 2016-2024 and a follow-up end date bounded
   to at most 1095 days and at most 31Dec2024, using a seeded RAND stream
   for reproducibility. */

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

proc print data=cohort_baseline(obs=10);
    title "First 10 patients in the synthetic cohort";
run;

proc means data=cohort_baseline n min max;
    var cohort_entry_dt fu_end_dt;
    title "Cohort entry / follow-up date ranges";
run;
