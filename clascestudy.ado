capture program drop clascestudy


program define clascestudy, rclass

        syntax  [varlist(default=none)], /// 
		IDvar(varlist max=1) ///
		DATevar(varlist max=1) ///
		EVDATevar(varlist max=1) ///
		RETurnvar(varlist max=1) /// 
		MARKETINDex(varlist max=1) ///
		ESTLBound(numlist max=1 integer) ///
		ESTUBound(numlist max=1 integer) ///
        EVLBound(numlist max=1 integer) ///
		EVUBound(numlist max=1 integer) ///
		ESTTRADEDays(numlist max=1 integer) ///
		EVTRADEDays(numlist max=1 integer) ///
		[OUTPutfile(string)	///
		FFFactors(varlist) ///
		NOadjbmp ///
		]

	qui preserve 

	/**********************************************************************************
		Sanity Checks
	**********************************************************************************/

	
	/* 	Check if the specified date variable has a date format */
	qui ds `datevar', has(format %t*) 
	if "`r(varlist)'" == "" {
		disp as err "The specified Datevar is not in date format"
		exit 451 /* Invalid values for time variable */
	}

	/* 	Check if the specified event date variable has a date format */
	qui ds `evdatevar', has(format %t*) /* Check if the specified date variable has a date format */
	if "`r(varlist)'" == "" {
		disp as err "The specified Datevar is not in date format"
		exit 451 /* Invalid values for time variable */
	}

	/* 	Check if the specified return variable has a numeric format */
	qui ds `returnvar', has(type numeric)
	if "`r(varlist)'" == "" {
		disp as err "The specified Returnvar is not numeric"
		exit 109 /* type missmatch */
	}

	/* 	nind is the index/indexes used to compute the normal returns */
	if "`marketindex'" != "" {
		local indexlist `marketindex' `fffactors'
		/* di "Indexlist is: `indexlist'"" */
	}
	else {
		disp as err "Market index must be specified"
		exit 198 /* Option incorrectly specified */
	}

	local nind : word count `indexlist' 
	/* 	Check if the index/indexes have a numeric format */
	tokenize "`indexlist'" 
	forvalues i = 1/`nind' {
		/* di "``i''" */
		qui ds ``i'', has(type numeric)
		if "`r(varlist)'" == "" {
			disp as err "The specified ``i'' is not numeric"
			exit 109 /* type missmatch */
		}
	}

	/* 	Check if the specified ID variable has a numeric format */
	qui ds `idvar', has(type numeric)
	if "`r(varlist)'" == "" {
		disp as err "The specified IDvar is not numeric"
		exit 109 /* type missmatch */
	}

	display "----------------------------------------------"
	display "--------- Parameters for Event Study ---------"
    display "----------------------------------------------"
	display "Estimation Window Lower Bound -"`estlbound'
	display "Estimation Window Upper Bound -"`estubound' 
	display "Event Window Lower Bound: "`evlbound' 
	display "Event Window Upper Bound: "`evubound' 
	display "Minimum Number of Trading Days during Estimation Window "`esttradedays'
	display "Minimum Number of Trading Days during Event Window "`evtradedays' 
	display "List of Indexes in Market Model `indexlist'"
    display "----------------------------------------------"
	display "

	/**********************************************************************************
		Check that maxvar is large enough for GRANK
		
		The GRANK calculation peaks at roughly 4 * (estlbound - estubound) * 
		(evubound - evlbound + 1) intermediate variables (two passes, each adding 
		rank-like and u-like columns proportional to est_len * ev_len).  For typical
		event-study windows this exceeds Stata's default maxvar of 5,000.
		
		Earlier versions of this program tried to auto-raise maxvar via save/clear/
		set maxvar/reload, but `set maxvar' has subtle restrictions across Stata
		flavors and versions that made this unreliable.  Cleanest contract: tell the
		user the exact command they need to run before loading data.
	**********************************************************************************/
	local est_len = `estlbound' - `estubound'
	local ev_len  = `evubound' - `evlbound' + 1
	local required_maxvar = 5 * `est_len' * `ev_len' + 2000

	if c(maxvar) < `required_maxvar' {
		di as err ""
		di as err "clascestudy: maxvar is too low for these window settings."
		di as err "             Current limit:  " c(maxvar)
		di as err "             Required:       `required_maxvar'  ( = 5 * `est_len' * `ev_len' + 2000 )"
		di as err ""
		di as err "Run this BEFORE your {bf:use} (or any other data-loading) command:"
		di as err ""
		di as err "    {bf:set maxvar `required_maxvar'}"
		di as err ""
		di as err "If the dataset is already loaded, also clear matrices first:"
		di as err ""
		di as err "    {bf:clear all}"
		di as err "    {bf:set maxvar `required_maxvar'}"
		di as err "    {bf:use ...}"
		di as err "    {bf:clascestudy ...}"
		di as err ""
		di as err "Reference ceilings on maxvar by Stata flavor:"
		di as err "    +------------------------------+"
		di as err "    |  Flavor         |   maxvar   |"
		di as err "    |-----------------+------------|"
		di as err "    |  BE             |     2,048  |"
		di as err "    |  IC  (old)      |    32,767  |"
		di as err "    |  SE             |    32,767  |"
		di as err "    |  MP             |   120,000  |"
		di as err "    +------------------------------+"
		exit 198
	}

	/**********************************************************************************
		Calculate Cumulative Abnormal Reuturns
	**********************************************************************************/

	/* 	Generate event time */
	sort `idvar' `datevar'
	qui {
	by `idvar': gen datenum = _n
	by `idvar': gen target = datenum if `datevar' == `evdatevar'
	egen td = min(target), by(`idvar')
	gen dif = datenum - td
	}
	/* Keep only the observations within the estimation and event window */
	qui keep if (dif>=`evlbound' & dif<=`evubound') | (dif>=-`estlbound' & dif<-`estubound')	

	/* 	Generate indicator that index is missing on that date */
	qui gen indexmiss = 0
	/* gen indexmiss = 0 */
	tokenize "`indexlist'" 
	forvalues i = 1/`nind' {
		/* di "``i''" */
		qui replace indexmiss = 1 if missing(``i'')
		/* qui replace indexmiss = 1 if missing(``i'') */
	}

	/* 	Generate the estimation window */
	qui {
	by `idvar': gen estwindow = 1 if dif >= -`estlbound' & dif < -`estubound' & ///
		!missing(`returnvar') & indexmiss == 0
	/* 	Generate the event window */
	by `idvar': gen eventwindow = 1 if dif >= `evlbound' & dif <= `evubound' &  ///
		!missing(`returnvar') & indexmiss == 0
	}
	/* 	Drop thinly traded stocks */
	qui egen estobs = count(estwindow), by(`idvar')
	qui egen eventobs = count(eventwindow), by(`idvar')
	qui keep if estobs >= `esttradedays' & eventobs >= `evtradedays'

	/* 	Generate new continuous ID variable */
	qui egen idnum = group(`idvar')

	/* 	Estimate Market Model for each company-event pair */
	qui gen pred_ret = .
	qui gen mean_rm = .
	qui gen var_rm = .
	qui gen nobs_rm = .
	qui su idnum
	scalar ncomp = r(max)
	forvalues i = 1(1)`=ncomp' {

		/* 	Estimate Market Model */
		qui reg `returnvar' `indexlist' if idnum == `i' & estwindow == 1

		/* 	Predicted 'normal' return */
		qui predict pred_ret_`i' if idnum == `i', xb
		qui replace pred_ret = pred_ret_`i' if idnum == `i'

		/* Mean market return during estimation window */
		qui su `marketindex' if idnum == `i' & estwindow == 1
		qui replace mean_rm = r(mean) if idnum == `i'
		/* Variance of market return during estimation window */
		qui replace var_rm = r(Var) if idnum == `i'
		/* No. of non-missing trading days in estimation window */
		qui replace nobs_rm = r(N) if idnum == `i'
        drop pred_ret_`i'
	}

	/* 	Calculate Abnormal Return (AR) */
	sort idnum `datevar'
	qui gen ar = `returnvar' - pred_ret 
    drop pred_ret

	/* Calculate variance of abnormal return during estimation window */
	qui gen var_ar = .
	qui gen nobs_ar = .
	forvalues i = 1(1)`=ncomp' {
		qui su ar if idnum == `i' & estwindow == 1
		qui replace var_ar = r(Var) if idnum == `i'
		qui replace nobs_ar = r(N) if idnum == `i'
	}

	/* 	Calculate no. of non-missing trading days during event window for each 
		company-event pair */
	forvalues j = `evlbound'(1)`evubound' {
		/* 	1) Backward aggregation if event window ends before event day at tau = 0 */
		if `evlbound' < 0 & `evubound' < 0 {
			local jj = -`j'
			qui gen evwindlen`jj' = .
			forvalues i = 1(1)`=ncomp' {
				qui su ar if idnum == `i' & dif>=`j' & dif<= `evubound'
				qui replace evwindlen`jj' = r(N) if idnum == `i'
			}
		}
		/* 	2) Forward aggregation if event window starts on/after event day at tau = 0 */
		else {
			qui gen evwindlen`j' = .
			forvalues i = 1(1)`=ncomp' {
				qui su ar if idnum == `i' & dif>=`evlbound' & dif<=`j'
				qui replace evwindlen`j' = r(N) if idnum == `i'
			}
		}
	}

	/* 	Calculate Cumulative Abnormal Return (CAR) */
	sort idnum `datevar'
	qui gen ar_temp = ar if dif>=`evlbound' & dif<=`evubound'
	qui replace ar_temp = 0 if ar_temp == .
	forvalues j = `evubound'(-1)`evlbound' {
		/* 	1) Backward aggregation if event window ends before event day at tau = 0 */
		if `evlbound' < 0 & `evubound' < 0 { 
			local evubound_temp = -`evubound'
			local jj = -`evlbound' + `j' + 1 /* +1 to correct event day 0 not being included */
			qui {
			by idnum: egen car`evubound_temp'to`jj' = sum(ar_temp)
			}
			qui replace ar_temp = 0 if dif == -`jj'
		}
		/* 	2) Forward aggregation if event window starts on/after event day at tau = 0 */
		else {
			qui {
			by idnum: egen car`evlbound'to`j' = sum(ar_temp)
			}
			qui replace ar_temp = 0 if dif == `j'
		}
	}

	/* 	Save temporary master file */
	capture: tempfile drop master
	qui save "`master'"

	/* 	Calculate Kolari  & Pynnonen (2010)'s rho */
	if "`noadjbmp'" == "" {
		qui keep if dif>=-`estlbound' & dif<-`estubound' /* Correlation of ARs during estimation window */
		qui keep `idvar' dif ar
		qui reshape wide ar, i(dif) j(`idvar')
		qui ds dif, not
		/* qui corr  `r(varlist)' */
		/*  Note: Use pwcorr because with many companies the rquirement that rows with any 
		missing return will be dropped is too restrictive (will result in no observation
		error)                                                                           */
		qui pwcorr `r(varlist)' 
		mata: C = st_matrix("r(C)")
		/* 	Mean correlation: diagonal elements of correlation matrix */
		mata: st_numscalar("rho_kolari", mean(select(vech(C),vech(C) :<1))) /* Matrix reshaped into a column vector */
	}
	/* 	Reshape event window variables from long to wide */
	use "`master'", clear
	sort idnum `datevar'
	qui keep idnum dif ar evwindlen* car* `marketindex' mean_rm var_rm ///
		nobs_rm var_ar nobs_ar
	qui replace dif=abs(dif) /* Note: Estimation window and event window cannot overlap */
	qui reshape wide ar `marketindex', i(idnum) j(dif)
	/* di "Kolari rho is: " rho_kolari */
	if "`noadjbmp'" == "" {
		qui gen rho = rho_kolari
	} 
	else {
		qui gen rho = 1
	}
	/**********************************************************************************
		Calculate Test Statistics
	**********************************************************************************/

	order *, sequential
	order idnum

	/* 	Correct Var(CAR) for estimation error */
	qui gen correction_denom = var_rm * nobs_rm /* correction factor in denominator */
	qui gen sum_rm = 0
	forvalues t = `evlbound'(1)`evubound' {
		if `t' < 0 {
			local tt = -`t'
			if `nind' == 1 {
				qui replace `marketindex'`tt' = 0 if `marketindex'`tt' == .
				qui replace sum_rm = sum_rm + `marketindex'`tt'
				/* correction factor in numerator */
				qui gen correction_num = (sum_rm - evwindlen`tt' * mean_rm)^2
                qui gen var_car`tt' = var_ar * (evwindlen`tt' + (evwindlen`tt'^2/nobs_ar) + (correction_num/correction_denom))
			    qui drop correction_num
			}
			else {
               qui gen var_car`tt' = var_ar * evwindlen`tt'
			}
		}
		else {
			if `nind' == 1 {
                qui replace `marketindex'`t' = 0 if `marketindex'`t' == .
				qui replace sum_rm = sum_rm + `marketindex'`t'
				/* correction factor in numerator */
				qui gen correction_num = (sum_rm - evwindlen`t' * mean_rm)^2
                qui gen var_car`t' = var_ar * (evwindlen`t' + (evwindlen`t'^2/nobs_ar) + (correction_num/correction_denom))
			    qui drop correction_num
			}
			else {
                qui gen var_car`t' = var_ar * evwindlen`t'
			}
		}
	}
    qui drop sum_rm correction_denom `marketindex'* mean_rm var_rm nobs_rm 


    /* 	Generate standardized abnormal returns */

    /* 	1.) For the estimation window */
    local estubound_temp = `estubound'+1  /* +1 because last day of estimation window is not included */
    forvalues t = `estubound_temp'(1)`estlbound' {
	    qui gen stdar`t' = ar`t' / sqrt(var_ar)
	}

    /*  2.) For the event window */
    forvalues t = `evlbound'(1)`evubound' {
        if `evlbound' < 0 & `evubound' < 0 {
            local tt = -`t'
            local evbound_temp = -`evubound'
            qui gen scar`evbound_temp'to`tt' = car`evbound_temp'to`tt' / sqrt(var_car`tt')
            qui su scar`evbound_temp'to`tt'
            qui gen lined_scar`tt' =  r(mean)
            qui gen lined_n`tt' = r(N)
            qui gen squ_dif_scar`tt' = (scar`evbound_temp'to`tt' - lined_scar`tt')^2
            qui su squ_dif_scar`tt'
            qui gen sum_squ_dif_scar`tt' = r(sum)
            qui gen csesc_var_scar`tt' = sum_squ_dif_scar`tt'/(lined_n`tt'-1)
            qui gen star_scar`evbound_temp'to`tt' = scar`evbound_temp'to`tt' / sqrt(csesc_var_scar`tt')
		    qui drop lined_scar`tt' lined_n`tt' squ_dif_scar`tt' sum_squ_dif_scar`tt' csesc_var_scar`tt'
        }
        else {
            qui gen scar`evlbound'to`t' = car`evlbound'to`t' / sqrt(var_car`t')
            qui su scar`evlbound'to`t'
            qui gen lined_scar`t' =  r(mean)
            qui gen lined_n`t' = r(N)
            qui gen squ_dif_scar`t' = (scar`evlbound'to`t' - lined_scar`t')^2
            qui su squ_dif_scar`t'
            qui gen sum_squ_dif_scar`t' = r(sum)
            qui gen csesc_var_scar`t' = sum_squ_dif_scar`t'/(lined_n`t'-1)
            qui gen star_scar`evlbound'to`t' = scar`evlbound'to`t' / sqrt(csesc_var_scar`t')				
		    qui drop lined_scar`t' lined_n`t' squ_dif_scar`t' sum_squ_dif_scar`t' csesc_var_scar`t'
        }
    }

    /*  Sanity check: standardized CAR should have variance of 1 */
    local tol = 0.0001 /* tolerance level for rounding errors */
    forvalues t = `evlbound'(1)`evubound' {
        if `evlbound' < 0 & `evubound' < 0 {
            local tt = -`t'
            local evbound_temp = -`evubound'
            qui su star_scar`evbound_temp'to`tt'
            local var = r(Var)
            assert inrange(`var', 1-`tol', 1+`tol')	
        }
        else {
            qui su star_scar`evlbound'to`t'
            local var = r(Var)
            assert inrange(`var', 1-`tol', 1+`tol')
        }
    }

    /*  Initialize output table matrix */
    unab cars: car*
    local ncars : word count `cars'
    matrix T = J(`ncars',15,.)
    matrix colname T = From To Mean SD tTest BMP adjBMP GRANK N evlbound evubound evtradedays estlbound estubound esttradedays
    local i = 1
    forvalues t = `evlbound'(1)`evubound' {
        if `evlbound' < 0 & `evubound' < 0 {
            local tt = -`t'
            local evbound_temp = -`evubound'
            matrix T[`i',1] = `evubound' 
            matrix T[`i',2] = `t'
            quietly summarize car`evbound_temp'to`tt'
            matrix T[`i',3] = r(mean)
            matrix T[`i',9] = r(N)
            matrix T[`i',10] = `evlbound'
            matrix T[`i',11] = `evubound'
            matrix T[`i',12] = `evtradedays'
            matrix T[`i',13] = `estlbound'
            matrix T[`i',14] = `estubound'
            matrix T[`i',15] = `esttradedays'
            local ++i
        }
        else {
            matrix T[`i',1] = `evlbound' 
            matrix T[`i',2] = `t'
            quietly summarize car`evlbound'to`t'
            matrix T[`i',3] = r(mean)
            matrix T[`i',9] = r(N)
            matrix T[`i',10] = `evlbound'
            matrix T[`i',11] = `evubound'
            matrix T[`i',12] = `evtradedays'
            matrix T[`i',13] = `estlbound'
            matrix T[`i',14] = `estubound'
            matrix T[`i',15] = `esttradedays'
            local ++i
        }
    }

    /*  Simple t-test (MacKinley, 1997) */
    local i = 1
    forvalues t = `evlbound'(1)`evubound' {
        if `evlbound' < 0 & `evubound' < 0 {
            local tt = -`t'
            local evbound_temp = -`evubound'
            qui replace car`evbound_temp'to`tt' = . if car`evbound_temp'to`tt' == 0  /* account for missing values */
		    qui replace var_car`tt' = . if var_car`tt' == 0	 /* account for missing values */
		    qui su car`evbound_temp'to`tt' 
		    scalar line_car`evbound_temp'to`tt' = r(mean)
		    qui su var_car`tt'
		    scalar sum_car`evbound_temp'to`tt' = r(sum)
		    scalar n_car`evbound_temp'to`tt' = r(N)
		    scalar var_line_car`evbound_temp'to`tt' = (1/n_car`evbound_temp'to`tt'^2)*sum_car`evbound_temp'to`tt'
		    scalar s_line_car`evbound_temp'to`tt' = sqrt(var_line_car`evbound_temp'to`tt')
            matrix T[`i',4] = s_line_car`evbound_temp'to`tt'
            scalar zstat`tt' = line_car`evbound_temp'to`tt'/s_line_car`evbound_temp'to`tt'
            scalar p_val`tt' = 2*(1-normal(abs(zstat`tt')))
            /* display "T-test of CAR`evubound'to`t':" p_val`tt'  */
            matrix T[`i',5] = p_val`tt'
            local ++i
		}
        else {
            qui replace car`evlbound'to`t' = . if car`evlbound'to`t' == 0  /* account for missing values */
		    qui replace var_car`t' = . if var_car`t' == 0	 /* account for missing values */
		    qui su car`evlbound'to`t' 
		    scalar line_car`evlbound'to`t' = r(mean)
		    qui su var_car`t'
		    scalar sum_car`evlbound'to`t' = r(sum)
		    scalar n_car`evlbound'to`t' = r(N)
		    scalar var_line_car`evlbound'to`t' = (1/n_car`evlbound'to`t'^2)*sum_car`evlbound'to`t'
		    scalar s_line_car`evlbound'to`t' = sqrt(var_line_car`evlbound'to`t')
            matrix T[`i',4] = s_line_car`evlbound'to`t'
            scalar zstat`t' = line_car`evlbound'to`t'/s_line_car`evlbound'to`t'
            scalar p_val`t' = 2*(1-normal(abs(zstat`t')))
            /* display "T-test of CAR`evubound'to`t':" p_val`t'  */
            matrix T[`i',5] = p_val`t'
            local ++i
        }
    }

    /*  Calculate BMP (Boehmer et al., 1991) and adjusted BMP (Kolari and Pynnonen, 2010) test */
    local i = 1
    forvalues t = `evlbound'(1)`evubound' {
        if `evlbound' < 0 & `evubound' < 0 {
            local tt = -`t'
            local evbound_temp = -`evubound'
            qui su scar`evbound_temp'to`tt'
            qui gen lined_scar`tt' =  r(mean)
            qui gen lined_n`tt' = r(N)
            qui gen squ_dif_scar`tt' = (scar`evbound_temp'to`tt' - lined_scar`tt')^2
            qui su squ_dif_scar`tt'
            qui gen sum_squ_dif_scar`tt' = r(sum)
            qui gen csesc_sd_scar`tt' = sqrt(sum_squ_dif_scar`tt'/(lined_n`tt'-1)) 
            /* BMP test statisitc */
            scalar zbmp`tt' = sqrt(lined_n`tt')*lined_scar`tt'/csesc_sd_scar`tt'
            scalar p_val`tt' = 2*(1-normal(abs(zbmp`tt')))
            /* display "BMP test of CAR`ubound'to`t':" p_val`tt' */
            matrix T[`i',6] = p_val`tt'
            /* Adjusted BMP test statisitc */
			if "`noadjbmp'" == "" {
				scalar bar_rho = rho
				scalar zbmp_adj`tt' = zbmp`tt' * sqrt((1-bar_rho)/(1+(lined_n`tt'-1)*bar_rho))
				scalar p_val`tt' = 2*(1-normal(abs(zbmp_adj`tt')))
				/* display "Adjusted BMP of CAR`ubound'to`t':" p_val`tt' */
				matrix T[`i',7] = p_val`tt'
			}
            qui drop lined_scar`tt' lined_n`tt' squ_dif_scar`tt' sum_squ_dif_scar`tt' csesc_sd_scar`tt' 
            local ++i
        }
        else {
            quietly summarize scar`evlbound'to`t'
            qui gen lined_scar`t' =  r(mean)
            qui gen lined_n`t' = r(N)
            qui gen squ_dif_scar`t' = (scar`evlbound'to`t' - lined_scar`t')^2
            qui su squ_dif_scar`t'
            qui gen sum_squ_dif_scar`t' = r(sum)
            qui gen csesc_sd_scar`t' = sqrt(sum_squ_dif_scar`t'/(lined_n`t'-1)) 
            /* BMP test statisitc */
            scalar zbmp`t' = sqrt(lined_n`t')*lined_scar`t'/csesc_sd_scar`t'
            scalar p_val`t' = 2*(1-normal(abs(zbmp`t')))
            /* display "BMP test of CAR`evlbound'to`t':" p_val`t' */
            matrix T[`i',6] = p_val`t'
            /* Adjusted BMP test statisitc */
			if "`noadjbmp'" == "" {
				scalar bar_rho = rho_kolari
            	scalar zbmp_adj`t' = zbmp`t' * sqrt((1-bar_rho)/(1+(lined_n`t'-1)*bar_rho))
            	scalar p_val`t' = 2*(1-normal(abs(zbmp_adj`t')))
				/* display "Adjusted BMP of CAR`evlbound'to`t':" p_val`t' */
				matrix T[`i',7] = p_val`t'
			}
            qui drop lined_scar`t' lined_n`t' squ_dif_scar`t' sum_squ_dif_scar`t' csesc_sd_scar`t'
            local ++i
        }
	}

    /*  Calculate GRANK statistic (Kolari and Pynnonen, 2012) */

    /* 	Ranking of GSAR */
    keep idnum stdar* star_*
    forvalues t = `evlbound'(1)`evubound' {
        if `evlbound' < 0 & `evubound' < 0 {
            local tt = -`t'
            local evbound_temp = -`evubound'
            /* 	For ease of notation star_scar`evbound_temp'to`tt is always named 
                rank`tt'_`estubound' because the upper bound is not part of the 
                estimation window                                                    */
            rowranks star_scar`evbound_temp'to`tt' stdar*, generate(rank`tt'_`estubound' - rank`tt'_`estlbound') 
		    qui egen t`tt' = rownonmiss(rank`tt'_*)
		    forvalues j = `estubound'(1)`estlbound' {
			    qui gen u`tt'_`j' = rank`tt'_`j'/(t`tt'+1) - 0.5
		    }
		    drop t`tt'
        }
        else {
            /* 	For ease of notation star_scar`evbound_temp'to`tt is always named 
                rank`tt'_`estubound' because the upper bound is not part of the 
                estimation window                                                    */
            rowranks star_scar`evlbound'to`t' stdar*, generate(rank`t'_`estubound' - rank`t'_`estlbound')
		    qui egen t`t' = rownonmiss(rank`t'_*)
		    forvalues j = `estubound'(1)`estlbound' {
			    qui gen u`t'_`j' = rank`t'_`j'/(t`t'+1) - 0.5
		    }
		    drop t`t'
		}
    }

    qui su idnum
    qui gen n = r(max)  
    local i = 1
   	forvalues t = `evlbound'(1)`evubound' {
        if `t' < 0 {
            local tt = -`t'
			forvalues j = `estubound'(1)`estlbound' {
				qui su u`tt'_`j'
				qui gen sum_u`tt'_`j' = r(sum)
				qui gen n_u`tt'_`j' = r(N)
				qui gen lined_u`tt'_`j' = sum_u`tt'_`j'/n_u`tt'_`j'
				qui gen sq_lined_u`tt'_`j' = (n_u`tt'_`j'/n) * lined_u`tt'_`j'^2
				qui drop sum_u`tt'_`j' n_u`tt'_`j'
			}
			qui egen sum_sq_lined_u`tt' = rowtotal(sq_lined_u`tt'_*)
			qui egen t`tt' = rownonmiss(sq_lined_u`tt'_*)
			qui scalar s_u_lined`tt' = sqrt(sum_sq_lined_u`tt'/t`tt')
			qui scalar u_lined`tt' = lined_u`tt'_`estubound' /* rank of SCAR */
			qui scalar z`tt' = u_lined`tt' / s_u_lined`tt'
			qui scalar t_grank`tt' = z`tt' * sqrt((t`tt' - 2) / (t`tt' - 1 - z`tt'^2))
			qui scalar t_grank_dof`tt' = t`tt'-2
			qui scalar p_val`tt' = 2*ttail(t_grank_dof`tt', abs(t_grank`tt'))
			matrix T[`i',8] = p_val`tt'
			local ++i
        } 
        else {
            forvalues j = `estubound'(1)`estlbound' {
                qui su u`t'_`j'
                qui gen sum_u`t'_`j' = r(sum)
                qui gen n_u`t'_`j' = r(N)
                qui gen lined_u`t'_`j' = sum_u`t'_`j'/n_u`t'_`j'
                qui gen sq_lined_u`t'_`j' = (n_u`t'_`j'/n) * lined_u`t'_`j'^2
                qui drop sum_u`t'_`j' n_u`t'_`j'
            }
            qui egen sum_sq_lined_u`t' = rowtotal(sq_lined_u`t'_*)
            qui egen t`t' = rownonmiss(sq_lined_u`t'_*)
            qui scalar s_u_lined`t' = sqrt(sum_sq_lined_u`t'/t`t')
            qui scalar u_lined`t' = lined_u`t'_`estubound' /* rank of SCAR */
            qui scalar z`t' = u_lined`t' / s_u_lined`t'
            qui scalar t_grank`t' = z`t' * sqrt((t`t' - 2) / (t`t' - 1 - z`t'^2))
            qui scalar t_grank_dof`t' = t`t'-2
            qui scalar p_val`t' = 2*ttail(t_grank_dof`t', abs(t_grank`t'))
            matrix T[`i',8] = p_val`t'
            local ++i
        }
    }


	/* 	Generate output file */
	if "`outputfile'" != "" {
		qui putexcel set "`outputfile'", sheet("CAR", replace) replace
		qui putexcel A1=matrix(T), colnames
	}

	/* output matrix */
	mata: CARS_AUX = st_matrix("T")
	mata: CARS = CARS_AUX[.,1..9]
	mata: st_matrix("CARS", CARS)
	matrix colname CARS = From To Mean SD tTest BMP adjBMP GRANK N
	matlist CARS, names(columns) title("Event Study Results:") format(%9.3g)

    return matrix CARS = CARS
    qui mata: mata clear
    qui scalar drop _all
    clear results
    qui capture restore

end
exit