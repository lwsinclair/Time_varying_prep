/* obs=max: the script simulates its own claims data (bounded by 50
   patients), then transforms it into 90-day intervals. The default
   100-observation guard would truncate the simulation, so it is lifted. */
options obs=max;
