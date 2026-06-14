/* obs=max: the script generates its own synthetic cohort (50 patients)
   via a bounded DO loop, so there is nothing large to cap and the
   default 100-observation guard would truncate the simulation. */
options obs=max;
