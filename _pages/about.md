---
title: About
permalink: /docs/about/
katex: True
---

<div class="lead" markdown="1">

### The origin

The OpenLISEM software is a physically-based modelling tool for hydrology, erosion and flooding at various spatial scales (plots to catchments and countries). It was initially developed as LISEM (Limburg Soil Erosion Model), and was created between 1989-1992 for the Limburg Waterboard to simulate detailed soil conservation management in the Netherlands (by Utrecht University, Wageningen University and the University of Amsterdam). The project lead was by Prof Dr Ad de Roo, who also developed Lisflood the basis for the [EFAS](https://european-flood.emergency.copernicus.eu/european-flood-awareness-system-efas) model.

The related LISEM software (a broader geo-spatial modelling tool) is documented in the [LISEM section](/lisem/).

### History  


**LISEM (De Roo et al.)**  
* 1989 - 1993 – Dutch government: first GIS integrated event-based erosion model, for soil conservation in the province of Limburg (NL).
These early versions made use of Local Drainage Direction (LDD) functionality to simulate a kinematic wave for overland flow. 
Linked with this flow simulation were erosive and depositional processes, together with expanding descriptings of catchment-scale hydrology.

**openLISEM (Jetten et al.)**
* 1993 - 2013 – Moved to windows and opensource, processes added: tillage effects, crusting and compaction, pesticides (various EU projects) 
* 2013 – 2016 – Flooding and 2D flow, urban environments: buildings, storm drains, culverts, rain harvesting (World Bank and UNHabitat projects) 
* 2016 – 2020 – Sediment dynamics in all 2D flows, parallel processing 
* 2020 – 2022 – Continuous modelling, added Evapotranspiration, Groundwater and baseflow, Dams, large scale. 
* 2022 - 2023 - Disolved and particulate pesticide dynamics in 1D flow (by Meindert Commelin)

**LISEM (Van de Bout)**
* 2014 - 2023 – multi-hazard model: landslides and debris/mudflows, detailed, event based, disaster oriented (World Bank projects, Italy, China)
Starting in 2014, a focus on natural hazard was brought to the model, starting with flash floods.
The move towards two-phase equations was made in 2017, and integrated slope stability was added.




### Maintainers:

- Victor Jetten (@vjetten) : main author, editor and code maintenance.
- Meindert Commelin (@mcommelin) : pesticide transport, documentation and code maintenance. 


- Bastian van den Bout (@bastianvandenbout) - developer of [LISEM](/lisem/)


If you plan to use this work in scientific research, a citation to a recent article on the development of LISEM would be appreciated.

### Licence
This work is published under the GNU general public licence version 3.
Please find a full version of this licence here: https://www.gnu.org/licenses/gpl-3.0.en.html 

This licence allows for free use and adaptation for non-commercial usage of the software.
When distributing altered code, credit must be given to the original authors, and this licence, or a compatible licence, must be maintained.
If the GNU-GPL3 licence does not work for your use-case, please contact on of the authors to explore other options.

### Development
Special thanks is given to all of the contributors to the LISEM code, and those that have otherwise helped with development.

The openLISEM model is under continuous development. The model has been developed in c++ combined with the qt UI libraries and the PCRaster Python libraries. The source code is openly available under GNU license, and development is a public process. While the model has undergone extensive testing, it is a large project and bugs and small errors are likely to be present in the code. Any of these can be reported online, or a solution can be presented to the source code directly.

openLISEM is created with:

- MSYS2 with MingW64, Qt and CMake (https://www.msys2.org/,http://qt.nokia.com/,https://cmake.org/)
- Qwt technical application widgets for Qt (http://qwt.sf.net)
- Flood source code derived from fullSWOF2D (http://www.univ-orleans.fr/mapmo/soft/FullSWOF/)
- Using openMP for parallel processing (https://www.openmp.org/)
- Using GDAL for map handling (https://gdal.org/)
- PCRaster lib map functions: (http://pcraster.geo.uu.nl/)

</div>

