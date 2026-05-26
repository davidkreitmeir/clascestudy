{smcl}
{* *! version 1.0.0  26 May 2026}{...}
{cmd:help clascestudy}
{hline}

{title:Title}

{p2colset 5 22 24 2}{...}
{p2col :{hi:clascestudy} {hline 2}}Classic (cross-sectional) financial event study with support for multiple event dates per firm{p_end}
{p2colreset}{...}


{title:Syntax}

{p 8 17 2}
{cmdab:clascestudy}
[{it:varlist}]
{cmd:,}
{it:options}

{synoptset 28 tabbed}{...}
{synopthdr}
{synoptline}
{syntab:Required}
{synopt :{opth id:var(varname)}}numeric variable that uniquely identifies each firm-event panel{p_end}
{synopt :{opth dat:evar(varname)}}trading date variable; must carry a Stata date format ({cmd:%t*}){p_end}
{synopt :{opth evdat:evar(varname)}}event date variable; must carry a Stata date format and be constant within {cmd:idvar}{p_end}
{synopt :{opth ret:urnvar(varname)}}daily return (numeric){p_end}
{synopt :{opth marketind:ex(varname)}}market-return variable used in the market model (numeric){p_end}
{synopt :{opt estlb:ound(#)}}estimation window starts at event-time {it:-estlbound}{p_end}
{synopt :{opt estub:ound(#)}}estimation window ends at event-time {it:-estubound} ({it:estubound < estlbound}){p_end}
{synopt :{opt evlb:ound(#)}}lower bound of event window (in trading days; negative, zero, or positive){p_end}
{synopt :{opt evub:ound(#)}}upper bound of event window ({it:evubound >= evlbound}){p_end}
{synopt :{opt esttrade:days(#)}}minimum valid trading days in the estimation window for a firm-event to be kept{p_end}
{synopt :{opt evtrade:days(#)}}minimum valid trading days in the event window for a firm-event to be kept{p_end}

{syntab:Optional}
{synopt :{opt fff:actors(varlist)}}additional numeric factors (e.g. SMB HML WML) appended to the market model{p_end}
{synopt :{opt outp:utfile(string)}}path to an {cmd:.xlsx} file in which the CAR table will be written{p_end}
{synopt :{opt no:adjbmp}}suppress the Kolari-Pynnonen adjusted-BMP correction{p_end}
{synoptline}
{p2colreset}{...}

{p 4 6 2}
A leading {cmd:*} for {it:varlist} is permitted but ignored; only the named options drive estimation.{p_end}


{title:Description}

{pstd}
{cmd:clascestudy} performs a classic, cross-sectional financial event study and
returns a table of cumulative abnormal returns (CARs) with four test statistics.
For each firm-event panel it fits a market model (optionally extended with
Fama-French / Carhart factors) on the estimation window, computes daily
abnormal returns over the event window, and aggregates them into CARs for every
sub-window that ends at the upper event bound (when the window straddles or
follows the event day) or starts at the lower event bound (when the window is
entirely pre-event).
{p_end}

{pstd}
The program is designed so that a single firm appearing in multiple events is
treated as multiple independent firm-event panels: each gets its own
market-model fit anchored on its own event date. The variable passed to
{opt idvar()} must therefore be unique across firm-event combinations, not
across firms. See the tutorial in the repository's {it:examples/} folder for
how to construct such an input.
{p_end}

{pstd}
The reported test statistics are:
{p_end}

{phang2}- Simple t-test (MacKinlay 1997){p_end}
{phang2}- BMP test (Boehmer, Musumeci, and Poulsen 1991){p_end}
{phang2}- Adjusted BMP / Kolari-Pynnonen (2010) - corrects BMP for cross-sectional correlation in abnormal returns{p_end}
{phang2}- GRANK rank-based test (Kolari and Pynnonen 2011){p_end}


{title:Options}

{dlgtab:Required}

{phang}
{opth idvar(varname)} numeric variable that uniquely identifies a firm-event
panel. If firm A has three event dates, the input dataset must contain three
distinct values of {opt idvar()} for firm A - one per event.
{p_end}

{phang}
{opth datevar(varname)} the calendar/trading date attached to each return
observation. Must have a Stata {cmd:%t*} date format.
{p_end}

{phang}
{opth evdatevar(varname)} the event date attached to the firm-event panel.
Must have a Stata date format and be constant within each value of
{opt idvar()}.
{p_end}

{phang}
{opth returnvar(varname)} numeric daily return.
{p_end}

{phang}
{opth marketindex(varname)} numeric market return used as the single
risk-factor in the market model. Required even when {opt fffactors()} is
supplied (the corresponding coefficient is then the market beta and the extra
factors are loaded on top).
{p_end}

{phang}
{opt estlbound(#)} positive integer. Estimation window starts at event-time
{it:-estlbound}.
{p_end}

{phang}
{opt estubound(#)} positive integer. Estimation window ends at event-time
{it:-estubound}. Must be strictly less than {opt estlbound()}; the day right
before event-time {it:-estubound} is excluded.
{p_end}

{phang}
{opt evlbound(#)} integer (can be negative). Lower bound of the event window
in trading days. {it:-k} means k trading days before the event; 0 is the event
day; positive values are post-event.
{p_end}

{phang}
{opt evubound(#)} integer. Upper bound of the event window; must satisfy
{it:evubound >= evlbound}.
{p_end}

{phang}
{opt esttradedays(#)} minimum number of non-missing trading days inside the
estimation window that a firm-event panel must have to enter the analysis.
Panels with thinner trading are dropped.
{p_end}

{phang}
{opt evtradedays(#)} same as {opt esttradedays()}, but for the event window.
{p_end}

{dlgtab:Optional}

{phang}
{opt fffactors(varlist)} additional numeric factors appended to the
market-model regression. Typical use is {cmd:fffactors(smb hml wml)} for a
Carhart 4-factor model.
{p_end}

{phang}
{opt outputfile(string)} path to an {cmd:.xlsx} file. The CAR table is written
to a sheet named {cmd:CAR}, with one row per cumulative window and columns
{it:From To Mean SD tTest BMP adjBMP GRANK N evlbound evubound evtradedays}
{it:estlbound estubound esttradedays}. The parent directory must already exist.
{p_end}

{phang}
{opt noadjbmp} suppresses the Kolari-Pynnonen adjustment to BMP. The
adjustment requires estimating an average pairwise correlation of
estimation-window abnormal returns across firm-events. Two situations where
this option is useful: (i) the firm-event set is very small (e.g. placebo
runs), in which case the correlation estimate is unstable; (ii) the
firm-event set is very large, in which case the pairwise correlation matrix
becomes slow to compute (cost grows quadratically in the number of
firm-events). In both cases, fall back on the simple BMP or GRANK columns.
{p_end}


{title:Aggregation convention}

{pstd}
The program reports cumulative abnormal returns for every nested sub-window of
the event window that contains the event-bound nearest the event day:
{p_end}

{phang2}{ul:Post-event / straddling case} ({it:evubound >= 0}): CARs are
aggregated {it:forward} from {it:evlbound}. Output rows are
{cmd:CAR[evlbound, evlbound]}, {cmd:CAR[evlbound, evlbound+1]}, ...,
{cmd:CAR[evlbound, evubound]}.{p_end}

{phang2}{ul:Pre-event case} ({it:evlbound < 0} and {it:evubound < 0}): CARs are
aggregated {it:backward} from {it:evubound}. Output rows are
{cmd:CAR[evubound, evubound]}, {cmd:CAR[evubound-1, evubound]}, ...,
{cmd:CAR[evlbound, evubound]}.{p_end}

{pstd}
This convention means the row whose {cmd:From} equals {cmd:To} is always the
single-day AR closest to the event, and successive rows extend the window away
from that anchor.
{p_end}


{title:Examples}

{pstd}{ul:Baseline market model, [0, +10] post-event window}{p_end}

{p 4 8 2}{cmd:. do clascestudy.ado}{p_end}
{p 4 8 2}{cmd:. clascestudy *, idvar(id) returnvar(ret) ///}{p_end}
{p 4 8 2}{cmd:     datevar(date) evdatevar(event_date) ///}{p_end}
{p 4 8 2}{cmd:     estlbound(280) estubound(30) evlbound(0) evubound(10) ///}{p_end}
{p 4 8 2}{cmd:     esttradedays(200) evtradedays(8) ///}{p_end}
{p 4 8 2}{cmd:     marketindex(rm) ///}{p_end}
{p 4 8 2}{cmd:     outputfile("cars_baseline.xlsx")}{p_end}

{pstd}{ul:Pre-event window, [-10, -1], to test for anticipation}{p_end}

{p 4 8 2}{cmd:. clascestudy *, idvar(id) returnvar(ret) ///}{p_end}
{p 4 8 2}{cmd:     datevar(date) evdatevar(event_date) ///}{p_end}
{p 4 8 2}{cmd:     estlbound(280) estubound(30) evlbound(-10) evubound(-1) ///}{p_end}
{p 4 8 2}{cmd:     esttradedays(200) evtradedays(8) ///}{p_end}
{p 4 8 2}{cmd:     marketindex(rm)}{p_end}

{pstd}{ul:Carhart 4-factor model}{p_end}

{p 4 8 2}{cmd:. clascestudy *, idvar(id) returnvar(ret) ///}{p_end}
{p 4 8 2}{cmd:     datevar(date) evdatevar(event_date) ///}{p_end}
{p 4 8 2}{cmd:     estlbound(280) estubound(30) evlbound(0) evubound(10) ///}{p_end}
{p 4 8 2}{cmd:     esttradedays(200) evtradedays(8) ///}{p_end}
{p 4 8 2}{cmd:     marketindex(rm) fffactors(smb hml wml) ///}{p_end}
{p 4 8 2}{cmd:     outputfile("cars_ff4.xlsx")}{p_end}

{pstd}{ul:Placebo run with small N - skip the Kolari-Pynnonen correction}{p_end}

{p 4 8 2}{cmd:. clascestudy *, idvar(id) returnvar(ret) ///}{p_end}
{p 4 8 2}{cmd:     datevar(date) evdatevar(event_date) ///}{p_end}
{p 4 8 2}{cmd:     estlbound(280) estubound(30) evlbound(0) evubound(10) ///}{p_end}
{p 4 8 2}{cmd:     esttradedays(200) evtradedays(8) ///}{p_end}
{p 4 8 2}{cmd:     marketindex(rm) noadjbmp}{p_end}

{pstd}
For an end-to-end tutorial that constructs the firm-event input from a raw
return panel and a list of event dates (following the Princeton DSS event
study guide), see the {cmd:examples/} folder of the GitHub repository.
{p_end}


{title:Stored results}

{pstd}{cmd:clascestudy} is {cmd:rclass}. It stores the following:{p_end}

{synoptset 18 tabbed}{...}
{p2col 5 18 22 2: Matrices}{p_end}
{synopt:{cmd:r(CARS)}}one row per cumulative window with columns
{it:From To Mean SD tTest BMP adjBMP GRANK N}. {it:Mean} is the cross-sectional
average CAR, {it:SD} its standard deviation, and {it:tTest}, {it:BMP},
{it:adjBMP}, {it:GRANK} are two-sided p-values from the four test
statistics.{p_end}
{p2colreset}{...}

{pstd}
The same table (with six extra columns recording the window parameters
{it:evlbound evubound evtradedays estlbound estubound esttradedays}) is written
to {opt outputfile()} if supplied.
{p_end}


{title:Notes}

{phang}
{cmd:o} The program uses {help preserve:preserve}/{help restore:restore}, so
the dataset in memory is unchanged on return.
{p_end}

{phang}
{cmd:o} The GRANK calculation builds roughly {it:4 * estimation-window length *
event-window length} intermediate variables, which for typical windows
exceeds Stata's default maxvar of 5,000.  {cmd:clascestudy} checks at the
start of each call and, if {help maxvar} is too low, exits with the exact
{cmd:set maxvar} command to run before loading data.  As a rule of thumb,
{cmd:set maxvar 16000} is plenty for typical windows (e.g. 250 estimation x
11 event days).  Reference ceilings: BE 2,048; IC and SE 32,767; MP 120,000.
{p_end}

{phang}
{cmd:o} Event time is {it:trading-day} time, not calendar-day time. The input
panel must contain only trading days (no weekends or holidays); otherwise
event-time offsets will not align across firm-events.
{p_end}

{phang}
{cmd:o} The GRANK calculation depends on {cmd:rowranks} from SSC; install with
{stata "ssc install rowranks":ssc install rowranks}.
{p_end}


{title:References}

{phang}
Boehmer, E., J. Musumeci, and A. B. Poulsen. 1991. Event-study methodology
under conditions of event-induced variance. {it:Journal of Financial Economics}
30(2): 253-272.
{p_end}

{phang}
Kolari, J. W., and S. Pynnonen. 2010. Event study testing with cross-sectional
correlation of abnormal returns. {it:Review of Financial Studies} 23(11):
3996-4025.
{p_end}

{phang}
Kolari, J. W., and S. Pynnonen. 2011. Nonparametric rank tests for event
studies. {it:Journal of Empirical Finance} 18(5): 953-971.
{p_end}

{phang}
MacKinlay, A. C. 1997. Event studies in economics and finance. {it:Journal of
Economic Literature} 35(1): 13-39.
{p_end}


{title:Author}

{pstd}David H. Kreitmeir{p_end}
{pstd}Email: {browse "mailto:d.h.kreitmeir@soton.ac.uk":d.h.kreitmeir@soton.ac.uk}{p_end}

{pstd}
The program was originally developed for Kreitmeir, Lane, and Raschky,
{it:The Value of Names: Civil Society, Information, and Governing Multinationals},
where it produced Figure 4, Figures C.5-C.8, and Table C.4. If you use it in
published work, please cite both the paper and the software entry in
{cmd:CITATION.bib}.
{p_end}
