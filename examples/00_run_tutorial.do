/******************************************************************************
  00_run_tutorial.do

  Runs the full tutorial end-to-end:
    1. simulate the data
    2. build the firm-event panel
    3. run the event study

  Usage:
    cd "<path to clascestudy repo>/examples"
    do 00_run_tutorial.do
******************************************************************************/

clear all
set more off

do 01_simulate_data.do
do 02_prepare_data.do
do 03_run_eventstudy.do

di as result _n "Tutorial finished."
