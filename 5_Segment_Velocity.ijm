// Adapted from the KymoAnalyzer segmental velocity workflow (Segments.ijm)
//
// Core KymoAnalyzer calculations were retained, including:
// - segment assignment from classified mitochondrial track ROIs;
// - neighbouring pause combination;
// - segmental velocity calculation;
// - run length and combined run length calculation;
// - pause duration and pause frequency calculation;
// - percent motion calculation.
//
// Main modifications in this version:
// - adapted to a flat Neurite_Tracks folder structure;
// - processes all kymographs in one shared Kymograph folder;
// - matches each kymograph to the correct CP_ROI file using the pipeline
//   filename convention;
// - extracts pixel size and frame interval from the original straightened
//   neurite stack metadata instead of requiring manual entry;
// - appends the kymograph base name to output files to prevent overwriting.


//This is a macro that determines the segments of all tracks saved for a movie

// Choose the directory to save the track coordinates and ROI managers;
print("\\Clear");
roiManager("Reset");

// define variabe used in both functions
var x=newArray();
var y=newArray();
var Xsegment=newArray();
var Ysegment=newArray();
var index=newArray();
var trackName

//input pixel size, frame rate and experiment folder
input = getDirectory("Choose Neurite_Tracks folder");

OriginalInput = input;
KymoInput = input + "Kymograph" + File.separator;
CPRoiInput = input + "CP_ROIs" + File.separator;

// Output folders
outputSegmentX = input + "Segment_Xcoor" + File.separator;
outputSegmentY = input + "Segment_Ycoor" + File.separator;
outputSegment_ROI = input + "Segment_ROIs" + File.separator;
outputInfo = input + "Info" + File.separator;
outputSVs = input + "Segmental_Velocities" + File.separator;
outputNV = input + "Net_Velocities" + File.separator;
outputPD = input + "PD" + File.separator;
outputPF = input + "PF" + File.separator;
outputPFperSec = input + "PFperSec" + File.separator;
outputsplitPD = input + "splitPD" + File.separator;
outputsplitPF = input + "splitPF" + File.separator;
outputsplitPFperSec = input + "splitPFperSec" + File.separator;
outputRL = input + "RL" + File.separator;
outputcomRL = input + "combinedRL" + File.separator;
outputcomSV = input + "combinedSV" + File.separator;
outputPM = input + "PM" + File.separator;
outputDataPerKymo = input + "DataPerKymograph" + File.separator;

File.makeDirectory(outputSegmentX);
File.makeDirectory(outputSegmentY);
File.makeDirectory(outputSegment_ROI);
File.makeDirectory(outputInfo);
File.makeDirectory(outputSVs);
File.makeDirectory(outputNV);
File.makeDirectory(outputPD);
File.makeDirectory(outputPF);
File.makeDirectory(outputPFperSec);
File.makeDirectory(outputsplitPD);
File.makeDirectory(outputsplitPF);
File.makeDirectory(outputsplitPFperSec);
File.makeDirectory(outputRL);
File.makeDirectory(outputcomRL);
File.makeDirectory(outputcomSV);
File.makeDirectory(outputPM);
File.makeDirectory(outputDataPerKymo);

//----------------------------------processes all tracks for one movie to assign Segments--------------------------------------------------------------------
KymoList = getFileList(KymoInput);
KymoList = Array.sort(KymoList);

for (fileIndex = 0; fileIndex < KymoList.length; fileIndex++) {

    if (endsWith(KymoList[fileIndex], ".tif") || endsWith(KymoList[fileIndex], ".tiff")) {

        kymoFile = KymoList[fileIndex];

		// Parse either old or new kymograph naming convention
		if (indexOf(kymoFile, " (Projected Kymograph)") != -1) {
		
		    // Original KymoAnalyzer naming
		    suffixStart = indexOf(kymoFile, " (Projected Kymograph)");
		    base = substring(kymoFile, 0, suffixStart);
		
		} else if (endsWith(kymoFile, "_kymograph.tif")) {
		
		    // New pipeline naming
		    base = replace(kymoFile, "_kymograph.tif", "");
		
		} else if (endsWith(kymoFile, "_kymograph.tiff")) {
		
		    // New pipeline naming (.tiff)
		    base = replace(kymoFile, "_kymograph.tiff", "");
		
		} else {
		
		    print("Could not parse kymograph filename:");
		    print(kymoFile);
		    continue;
		}
		
		// Determine the original straightened neurite filename.
		// Support both the original KymoAnalyzer naming and the newer pipeline naming.
		
		originalFile1 = base + ".tif";
		originalFile2 = replace(base, "_Neurite", ".tif_Neurite") + ".tif";
		
		if (File.exists(OriginalInput + originalFile1)) {
		    originalFile = originalFile1;
		} else if (File.exists(OriginalInput + originalFile2)) {
		    originalFile = originalFile2;
		} else {
		    print("Could not find original straightened file for:");
		    print(kymoFile);
		    print("Tried:");
		    print(originalFile1);
		    print(originalFile2);
		    continue;
		}

        //originalFile = base + ".tif";

        cpRoiFile = "CP_" + baseName(kymoFile) + ".zip";

        if (!File.exists(CPRoiInput + cpRoiFile)) {
            print("Missing CP ROI file for:");
            print(kymoFile);
            print("Expected:");
            print(CPRoiInput + cpRoiFile);
            continue;
        }

        // Open original file to read calibration
        open(OriginalInput + originalFile);

        getPixelSize(unit, pixelWidth, pixelHeight, voxelDepth);
        PxlSize = pixelWidth;

        frameIntervalSec = Stack.getFrameInterval();

        if (frameIntervalSec <= 0) {
            close();
            exit("Frame interval metadata missing in:\n" + originalFile);
        }

        Frame = 1 / frameIntervalSec;
        Factor = 10 / Frame;

        print("========== Original calibration ==========");
        print("Original file: " + originalFile);
        print("Pixel size: " + PxlSize + " " + unit + "/pixel");
        print("Frame interval: " + frameIntervalSec + " sec/frame");
        print("Frame rate: " + Frame + " frames/sec");
        print("==========================================");

        close();

        // Open kymograph and classified CP ROIs
        open(KymoInput + kymoFile);
        roiManager("Reset");
        roiManager("Open", CPRoiInput + cpRoiFile);
        setOption("Show All", true);

        name = baseName(kymoFile);
        print("Processing segments for: " + name);

        count = roiManager("Count");
        trackCount = count;
        Index = newArray();
        Name = newArray();

        for (k = 0; k < count; k++) {
            roiManager("Select", k);

            if (startsWith(Roi.getName, "anterograde")) {
                Index = Array.concat(Index, k);
                Name = Array.concat(Name, Roi.getName);
            }

            if (startsWith(Roi.getName, "retrograde")) {
                Index = Array.concat(Index, k);
                Name = Array.concat(Name, Roi.getName);
            }

            if (startsWith(Roi.getName, "reversal")) {
                Index = Array.concat(Index, k);
                Name = Array.concat(Name, Roi.getName);
            }
        }

        for (j = 0; j < Index.length; j++) {
            currentBase = name;
            AssignSegments(Index[j]);
            SegmentalVelocities(Name[j]);
        }

        // Save segment ROI file
        count = roiManager("Count");
        array = newArray(count);

        for (j = 0; j < count; j++) {
            array[j] = j;
        }

        roiManager("Select", array);
        roiManager("Save", outputSegment_ROI + "SegmentROI_" + name + ".zip");

        roiManager("Reset");
        close();
    }
}
//----------------------------------processes all tracks for one movie to calculate segmental velocities and net velocities--------------------------------------------------------------------

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//----------------------------------FUNCTION TO ASSIGN SEGMENTS-----------------------------------------------------------------------------------
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

//**********************************new function**************************************************************************************************
function AssignSegments(track){
	roiManager("Select",track);
	roiName = Roi.getName;
	trackName = substring(roiName, lengthOf(roiName) - 8, lengthOf(roiName));
	
	// xTemp and yTemp are arrays with the original xy coordinates of the clicked polyline
	getSelectionCoordinates(xTemp,yTemp);
	
	// rewriting coordinates if track was clicked from the bottom
	// xTemp2 and yTemp2 is new array of xy coordinates that start at the beginning of the movie
	// x and y are the same arrays as xTemp2 and yTemp2 for use in the second function
	j=yTemp.length;
	xTemp2=newArray();
	yTemp2=newArray();
	x=newArray();
	y=newArray();
	if (yTemp[0] > yTemp[yTemp.length-1]){
		for (i=0;i<yTemp.length;i++){
			j=j-1;
			xTemp2=Array.concat(xTemp2,xTemp[j]);
			yTemp2=Array.concat(yTemp2,yTemp[j]);	
			x=Array.concat(x,xTemp[j]);
			y=Array.concat(y,yTemp[j]);	
		}
	} else {
		for (i=0;i<yTemp.length;i++){
			xTemp2=Array.concat(xTemp2,xTemp[i]);
			yTemp2=Array.concat(yTemp2,yTemp[i]);
			x=Array.concat(x,xTemp[i]);
			y=Array.concat(y,yTemp[i]);
		}
	}

	// calculating velocities of segments as defined by polyline to find pauses
	SVTemp=newArray();
	for (i=0;i<xTemp2.length-1;i++){
		distance=PxlSize*(xTemp2[i+1]-xTemp2[i]);
		time=(yTemp2[i+1]-yTemp2[i]+1)/Frame;
		SV=distance/time;
		SVTemp=Array.concat(SVTemp,SV);	
	}
	
	// finding pauses that are neighboring
	index=newArray();
	for (i=0;i<SVTemp.length-1;i++){
		// removing neighboring pauses
		if (abs(SVTemp[i])<0.1/Factor && abs(SVTemp[i+1])<0.1/Factor){
				index=Array.concat(index,i+1);
		}
	}

	for (i=0;i<index.length;i++){
		xTemp2[index[i]]="NaN";
		yTemp2[index[i]]="NaN";
	}

	//combining neighboring pauses
	// xTemp3 and yTemp3 are arrays with the xy coordinates after pauses are combined
	xTemp3=newArray();
	yTemp3=newArray();
	for (i=0;i<xTemp2.length;i++){
		if (startsWith(xTemp2[i],"NaN")){			
		} else {
			xTemp3=Array.concat(xTemp3,xTemp2[i]);	
		}
		if (startsWith(yTemp2[i],"NaN")){		
		} else {
			yTemp3=Array.concat(yTemp3,yTemp2[i]);	
		}
	}

	// printing info for combined pauses
	if (index.length>0){	
	print("Number of neighboring pauses combined: ",trackName,":", index.length+1);
	}

	//calculating segmental velocities to combine segments with similar velocity
	SVTemp=newArray();
	for (i=0;i<xTemp3.length-1;i++){
		distance=PxlSize*(xTemp3[i+1]-xTemp3[i]);
		time=(yTemp3[i+1]-yTemp3[i]+1)/Frame;
		SV=distance/time;
		SVTemp=Array.concat(SVTemp,SV);	
	}
	//Array.show(xTemp3,yTemp3,SVTemp);
	//waitForUser;
	
	// finding segments with similar velocity
	// XsegmentTemp and YsegmentTemp are arrays with xy coordinates of defined segments 
	index=newArray();
	
	ThreshFast=0.05/Factor;
	ThreshSlow=0.2/Factor;
	InfoSeg=File.open(outputInfo+"SegmentThresholds.txt");
	print(InfoSeg, "Threshold for SV>= 3 µm/sec: " + ThreshFast);
	print(InfoSeg, "Threshold for SV< 3 µm/sec: " + ThreshSlow);
	File.close(InfoSeg);
	for (i=0;i<SVTemp.length-1;i++){
		
		if (SVTemp[i]>=3/Factor){
			a=SVTemp[i]-ThreshFast*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
			b=SVTemp[i]+ThreshFast*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
			
			if (SVTemp[i]>=0 && a<0){
				a=0;
			}
			if (SVTemp[i]<=0 && b>0){
				b=0;
			}
		} else {
			a=SVTemp[i]-ThreshSlow*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
			b=SVTemp[i]+ThreshSlow*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
				
			if (SVTemp[i]>=0 && a<0){
				a=0;
			}
			if (SVTemp[i]<=0 && b>0){
				b=0;
			}
		}

		if (SVTemp[i+1]>a && SVTemp[i+1]<b){
		} else {
			index=Array.concat(index,i+1);
		}
	}
	
	XsegmentTemp=newArray();
	YsegmentTemp=newArray();
	XsegmentTemp=Array.concat(XsegmentTemp,xTemp3[0]);
	YsegmentTemp=Array.concat(YsegmentTemp,yTemp3[0]);
	for (i=0;i<index.length;i++){
		XsegmentTemp=Array.concat(XsegmentTemp,xTemp3[index[i]]);
		YsegmentTemp=Array.concat(YsegmentTemp,yTemp3[index[i]]);
	}
	XsegmentTemp=Array.concat(XsegmentTemp,xTemp3[xTemp3.length-1]);
	YsegmentTemp=Array.concat(YsegmentTemp,yTemp3[yTemp3.length-1]);

	// repeat segment definition to combine segments with similar "average" velocity
	SVTemp=newArray();
	for (i=0;i<XsegmentTemp.length-1;i++){
		distance=PxlSize*(XsegmentTemp[i+1]-XsegmentTemp[i]);
		time=(YsegmentTemp[i+1]-YsegmentTemp[i]+1)/Frame;
		SV=distance/time;
		SVTemp=Array.concat(SVTemp,SV);	
	}
		
	// finding segments with similar velocity
	// Xsegment and Ysegment are arrays with xy coordinates of defined segments 
	index=newArray();
	for (i=0;i<SVTemp.length-1;i++){
		
		if (SVTemp[i]>=3/Factor){
			a=SVTemp[i]-ThreshFast*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
			b=SVTemp[i]+ThreshFast*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
			
			if (SVTemp[i]>=0 && a<0){
				a=0;
			}
			if (SVTemp[i]<=0 && b>0){
				b=0;
			}
		} else {
			a=SVTemp[i]-ThreshSlow*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
			b=SVTemp[i]+ThreshSlow*(abs(SVTemp[i]));			//this is a threshold in which the slope can change, should be refined based on data
				
			if (SVTemp[i]>=0 && a<0){
				a=0;
			}
			if (SVTemp[i]<=0 && b>0){
				b=0;
			}
		}

		if (SVTemp[i+1]>a && SVTemp[i+1]<b){
		} else {
			index=Array.concat(index,i+1);
		}
	}

	Xsegment=newArray();
	Ysegment=newArray();
	Xsegment=Array.concat(Xsegment,XsegmentTemp[0]);
	Ysegment=Array.concat(Ysegment,YsegmentTemp[0]);
	for (i=0;i<index.length;i++){
		Xsegment=Array.concat(Xsegment,XsegmentTemp[index[i]]);
		Ysegment=Array.concat(Ysegment,YsegmentTemp[index[i]]);
	}
	Xsegment=Array.concat(Xsegment,XsegmentTemp[XsegmentTemp.length-1]);
	Ysegment=Array.concat(Ysegment,YsegmentTemp[YsegmentTemp.length-1]);

//----------------Writes Result Files--------------------------------------------------------
	Xseg=File.open(outputSegmentX+"SegmentsX_"+trackName+"_"+currentBase+".txt");
	for(i=0;i<Xsegment.length;i++){
		print(Xseg,Xsegment[i]);
	}
	File.close(Xseg);
	
	Yseg=File.open(outputSegmentY+"SegmentsY_"+trackName+"_"+currentBase+".txt");
	for(i=0;i<Ysegment.length;i++){
		print(Yseg,Ysegment[i]);
	}
	File.close(Yseg);
	
//-----------------Shows Assigned Segments----------------------------------------------------
	makeSelection("polyline", Xsegment,Ysegment);
	roiManager("Add");
	trackCount=roiManager("Count");
	roiManager("Select",trackCount-1);
	roiManager("Rename","Segment_"+trackName);
	roiManager("Set Color","magenta");
	roiManager("Set Line Width", 1);
}

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//----------------------------------FUNCTION TO CALCULATE SEGMENTAL VELOCITIES--------------------------------------------------------------------
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
function SegmentalVelocities(name){
	//waitForUser;
	//add distance for each polyline segment for one segment
	distance=newArray();
	for (i=0;i<Xsegment.length-1;i++){
		dX=PxlSize*(Xsegment[i+1]-Xsegment[i]);
		distance=Array.concat(distance,dX);	
	}

	// calculate the duration of one segment
	// has to be dY+1 (frame). dY is differences between time stamps of when the capture started, however, 
	// the duration of the movie is the difference of when the first picture was taken until the last picture 
	// was taken plus the duration of the last frame. 

	time=newArray();
	for (i=0;i<Ysegment.length-1;i++){
		dY=(Ysegment[i+1]-Ysegment[i]+1)/Frame;
		time=Array.concat(time,dY);
	}

	SegVel=newArray();
	for (i=0;i<time.length;i++){
		SegVel=Array.concat(SegVel,distance[i]/time[i]);
	}
	
	//calculating segmental run length
	RL=newArray();
	for (i=0;i<SegVel.length;i++){
		if (abs(SegVel[i])>0.1/Factor){
			RL=Array.concat(RL,distance[i]);
		}
	}

	// calculating %time in motion
	// distance... array with RL
	// time... array with number of frames+1/framerate
	// for %time in motion, find all ante/retro segments, add number of frames
	sumAnte=newArray();
	sumRetro=newArray();
	sumPause=newArray();
	sumTotal=newArray();
	for (i=0; i<distance.length;i++){
		sumTotal=Array.concat(sumTotal, time[i]);
		if (abs(distance[i]/time[i])>0.1/Factor){
			if (distance[i]>0){
				sumAnte=Array.concat(sumAnte,time[i]);
			}
			if (distance[i]<0){
				sumRetro=Array.concat(sumRetro,time[i]);
			}
		}
		if (abs(distance[i]/time[i])<=0.1/Factor){
			sumPause=Array.concat(sumPause, time[i]);
		}
	}
	
	anteTime=0;
	retroTime=0;
	pauseTime=0;
	totalTime=0;
	for (i=0; i<sumAnte.length; i++){
		anteTime=anteTime+sumAnte[i];
	}
	for (i=0; i<sumRetro.length; i++){
		retroTime=retroTime+sumRetro[i];
	}
	for (i=0; i<sumPause.length; i++){
		pauseTime=pauseTime+sumPause[i];
	}
	for (i=0; i<sumTotal.length; i++){
		totalTime=totalTime+sumTotal[i];
	}

	anteMotion=100*anteTime/totalTime;
	retroMotion=100*retroTime/totalTime;
	pauseMotion=100*pauseTime/totalTime;
		
	// calculating combined run length
	//tempRL is an array that also contains run length of pauses in order to calculate combined RL
	tempRL=newArray();
	for (i=0;i<SegVel.length;i++){	
		tempRL=Array.concat(tempRL,distance[i]);
	}

	tempFrames=newArray();
	for (i=0;i<Ysegment.length-1;i++){
		dY=Ysegment[i+1]-Ysegment[i];
		tempFrames=Array.concat(tempFrames,dY);
	}
	
	//calculating combined segmental run length
	comRL=newArray();
	comTime=newArray;
	combinedRL=0;
	combinedFrames=0;
	for (i=0;i<SegVel.length;i++){
		done=false;
		while (SegVel[i]>0.1/Factor && done!=true){
			combinedRL=combinedRL+tempRL[i];
			combinedFrames=combinedFrames+tempFrames[i];
			
			if (i==SegVel.length-1){
				done=true;
				i--;
			}
			i++;
			
			if(SegVel[i]<=0.1/Factor){
				i--;
				done=true;
			}
		}
		if (combinedRL!=0){
			comRL=Array.concat(comRL,combinedRL);
			combinedTime=(combinedFrames+1)/Frame;
			comTime=Array.concat(comTime,combinedTime);
		}
		combinedRL=0;
		combinedFrames=0;
		
		while (SegVel[i]<-0.1/Factor && done!=true){
			combinedRL=combinedRL+tempRL[i];
			combinedFrames=combinedFrames+tempFrames[i];
			if (i==SegVel.length-1){
				done=true;
				i--;
			}
			i++;
			if(SegVel[i]>=-0.1/Factor){
				i--;
				done=true;
			}
		}
		if (combinedRL!=0){
			comRL=Array.concat(comRL,combinedRL);
		}
		if (combinedFrames!=0){
			combinedTime=(combinedFrames+1)/Frame;
			comTime=Array.concat(comTime,combinedTime);
		}
		combinedRL=0;
		combinedFrames=0;
	}


	comSV = newArray();
	nCom = minOf(comRL.length, comTime.length);
	
	for (i = 0; i < nCom; i++) {
	    comSV = Array.concat(comSV, comRL[i] / comTime[i]);
	}

	segVel = File.open(outputSVs + "SV_" + trackName + "_" + currentBase + ".txt");
	for(i=0;i<SegVel.length;i++){
		if (abs(SegVel[i])>0.1/Factor){
			print(segVel,SegVel[i]);
		}
	}
	File.close(segVel);
	
	segRL = File.open(outputRL + "RL_" + trackName + "_" + currentBase + ".txt");
	for(i=0;i<RL.length;i++){
		print(segRL,RL[i]);
	}
	File.close(segRL);

	percentMotion = File.open(outputPM + "PM_" + trackName + "_" + currentBase + ".txt");
	print(percentMotion,anteMotion);
	print(percentMotion,retroMotion);
	print(percentMotion,pauseMotion);
	File.close(percentMotion);

	combinedRL = File.open(outputcomRL + "comRL_" + trackName + "_" + currentBase + ".txt");
	for(i=0;i<comRL.length;i++){
		print(combinedRL,comRL[i]);
	}
	File.close(combinedRL);

	combinedSV = File.open(outputcomSV + "comSV_" + trackName + "_" + currentBase + ".txt");
	for(i=0;i<comSV.length;i++){
		print(combinedSV,comSV[i]);
	}
	File.close(combinedSV);

	PD=newArray();							//a pause is defined as a segment with a velocity < 0.1 µm/sec
	for (i=0; i<SegVel.length;i++){
		if (abs(SegVel[i])<=0.1/Factor){
			PD=Array.concat(PD,time[i]);			//pause duration in sec
		}
	}
	pauses = File.open(outputPD + "PD_" + trackName + "_" + currentBase + ".txt");
	for(i=0;i<PD.length;i++){
		print(pauses,PD[i]);
	}
	File.close(pauses);

	//h=getHeight();
	//length=y[y.length-1]-y[0];
	//minLength=h-10;
	//if (length>minLength){
	duration=(y[y.length-1]-y[0]+1)/Frame;
	PFperSec=PD.length/duration;	
	pauses = File.open(outputPF + "PF_" + trackName + "_" + currentBase + ".txt");
	print(pauses,PD.length);
	File.close(pauses);

	pauses = File.open(outputPFperSec + "PFperSec_" + trackName + "_" + currentBase + ".txt");
	print(pauses,PFperSec);
	File.close(pauses);
	//}

	//split pauses into anterograde and retrograde pauses
	if (startsWith(name,"anterograde")){
		PD=newArray();							//a pause is defined as a segment with a velocity < 0.1 µm/sec
		for (i=0; i<SegVel.length;i++){
			if (abs(SegVel[i])<=0.1/Factor){
				PD=Array.concat(PD,time[i]);			//pause duration in sec
			}
		}
		pauses = File.open(outputsplitPD + "antePD_" + trackName + "_" + currentBase + ".txt");
		for(i=0;i<PD.length;i++){
			print(pauses,PD[i]);
		}
		File.close(pauses);
	
		//h=getHeight();
		//length=y[y.length-1]-y[0];
		//minLength=h-10;
		//if (length>minLength){
		duration=(y[y.length-1]-y[0]+1)/Frame;
		PFperSec=PD.length/duration;	
		pauses = File.open(outputsplitPF + "antePF_" + trackName + "_" + currentBase + ".txt");
		print(pauses,PD.length);
		File.close(pauses);
	
		pauses = File.open(outputsplitPFperSec + "antePFperSec_" + trackName + "_" + currentBase + ".txt");
		print(pauses,PFperSec);
		File.close(pauses);
		//}
	}

	if (startsWith(name,"retrograde")){
		PD=newArray();							//a pause is defined as a segment with a velocity < 0.1 µm/sec
		for (i=0; i<SegVel.length;i++){
			if (abs(SegVel[i])<=0.1/Factor){
				PD=Array.concat(PD,time[i]);			//pause duration in sec
			}
		}
		pauses = File.open(outputsplitPD + "retroPD_" + trackName + "_" + currentBase + ".txt");
		for(i=0;i<PD.length;i++){
			print(pauses,PD[i]);
		}
		File.close(pauses);
	
		//h=getHeight();
		//length=y[y.length-1]-y[0];
		//minLength=h-10;
		//if (length>minLength){
		duration=(y[y.length-1]-y[0]+1)/Frame;
		PFperSec=PD.length/duration;	
		pauses = File.open(outputsplitPF + "retroPF_" + trackName + "_" + currentBase + ".txt");
		print(pauses,PD.length);
		File.close(pauses);
	
		pauses = File.open(outputsplitPFperSec + "retroPFperSec_" + trackName + "_" + currentBase + ".txt");
		print(pauses,PFperSec);
		File.close(pauses);
		//}
	}

	if (startsWith(name,"reversal")){
		//waitForUser;
		antePD=newArray();
		retroPD=newArray();								//a pause is defined as a segment with a velocity < 0.1 µm/sec
		revPD=newArray();
		if (abs(SegVel[0])<=0.1/Factor && SegVel[1]>0.1/Factor){
			antePD=Array.concat(antePD,time[0]);					//pause duration in sec
		}

		//a pause is defined as a segment with a velocity < 0.1 µm/sec
		if (abs(SegVel[0])<=0.1/Factor && SegVel[1]<-0.1/Factor){
			retroPD=Array.concat(retroPD,time[0]);					//pause duration in sec
		}
		
		for (i=1; i<SegVel.length-1;i++){
			if (abs(SegVel[i])<=0.1/Factor){
				if (SegVel[i-1]>0.1/Factor && SegVel[i+1]>0.1/Factor){
					antePD=Array.concat(antePD,time[i]);			//pause duration in sec
				}
						
				if (SegVel[i-1]<-0.1/Factor && SegVel[i+1]<-0.1/Factor){
					retroPD=Array.concat(retroPD,time[i]);			//pause duration in sec
				}
				if (SegVel[i-1]<-0.1/Factor && SegVel[i+1]>0.1/Factor){
					revPD=Array.concat(revPD,time[i]);			//pause duration in sec
				}
				if (SegVel[i-1]>0.1/Factor && SegVel[i+1]<-0.1/Factor){
					revPD=Array.concat(revPD,time[i]);			//pause duration in sec
				}
			}
		}

		if (abs(SegVel[SegVel.length-1])<=0.1/Factor && SegVel[SegVel.length-2]>0.1/Factor){
			antePD=Array.concat(antePD,time[time.length-1]);					//pause duration in sec
		}

		//a pause is defined as a segment with a velocity < 0.1 µm/sec
		if (abs(SegVel[SegVel.length-1])<=0.1/Factor && SegVel[SegVel.length-2]<-0.1/Factor){
			retroPD=Array.concat(retroPD,time[time.length-1]);					//pause duration in sec
		}

		pauses = File.open(outputsplitPD + "antePD_" + trackName + "_" + currentBase + ".txt");
		for(i=0;i<antePD.length;i++){
			print(pauses,antePD[i]);
		}
		File.close(pauses);
		pauses = File.open(outputsplitPD + "retroPD_" + trackName + "_" + currentBase + ".txt");
		for(i=0;i<retroPD.length;i++){
			print(pauses,retroPD[i]);
		}
		File.close(pauses);
		pauses = File.open(outputsplitPD + "revPD_" + trackName + "_" + currentBase + ".txt");
		for(i=0;i<revPD.length;i++){
			print(pauses,revPD[i]);
		}
		File.close(pauses);
		//h=getHeight();
		//length=y[y.length-1]-y[0];
		//minLength=h-10;
		//if (length>minLength){
		duration=(y[y.length-1]-y[0]+1)/Frame;
		antePFperSec=antePD.length/duration;	
		retroPFperSec=retroPD.length/duration;	
		revPFperSec=revPD.length/duration;	
		pauses = File.open(outputsplitPF + "antePF_" + trackName + "_" + currentBase + ".txt");
		print(pauses,antePD.length);
		File.close(pauses);
	
		pauses = File.open(outputsplitPFperSec + "antePFperSec_" + trackName + "_" + currentBase + ".txt");
		print(pauses,antePFperSec);
		File.close(pauses);
	
		pauses = File.open(outputsplitPF + "retroPF_" + trackName + "_" + currentBase + ".txt");
		print(pauses,retroPD.length);
		File.close(pauses);
	
		pauses = File.open(outputsplitPFperSec + "retroPFperSec_" + trackName + "_" + currentBase + ".txt");
		print(pauses,retroPFperSec);
		File.close(pauses);

		pauses = File.open(outputsplitPF + "revPF_" + trackName + "_" + currentBase + ".txt");
		print(pauses,revPD.length);
		File.close(pauses);
	
		pauses = File.open(outputsplitPFperSec + "revPFperSec_" + trackName + "_" + currentBase + ".txt");
		print(pauses,revPFperSec);
		File.close(pauses);
		//}
	}
	
}// parenthesis function SegmentalVelocities

run("Close All");

selectWindow("Log"); 
run("Close"); 


function baseName(fileName) {
    temp = replace(fileName, ".tiff", "");
    temp = replace(temp, ".tif", "");
    return temp;
}

exit("Done");

	