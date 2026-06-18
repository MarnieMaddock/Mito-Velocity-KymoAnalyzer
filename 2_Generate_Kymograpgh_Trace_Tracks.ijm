// Adapted from the KymoAnalyzer Fiji workflow developed by Neumann et al. 2017
//
// This macro retains the KymoAnalyzer-style mitochondrial track annotation
// steps, including manual polyline tracing, track ROI naming, duplicate-track
// removal, horizontal-track quality checks and ROI export.
//
// The main modification is that kymographs are generated from straightened
// neurite time-series images produced by the preceding preprocessing macro,
// rather than from axon/neurite polylines drawn directly on the original movie.
// The macro automatically draws a centre line across each straightened neurite
// image and uses the full image height as the kymograph sampling width.

// Ask user to select folder containing straightened neurite time-series images
dir1 = getDirectory("Choose source folder of neurite tracks");
// Create output folder for generated kymographs
resultsDir = dir1 + "Kymograph" + File.separator;
File.makeDirectory(resultsDir);

// Create output folder for track quality-control reports
outputInfo = resultsDir + "Track_check_info" + File.separator;
File.makeDirectory(outputInfo);

// Create output folder for mitochondrial track ROIs
outputROI = resultsDir + "Track_ROIs" + File.separator;
File.makeDirectory(outputROI);

// Start processing all images in selected folder
dir2 = resultsDir;
processFolder(dir1);

// -------------------------
// Process folder
// -------------------------
function processFolder(dir1) {
    list = getFileList(dir1);
    list = Array.sort(list);
    for (i = 0; i < list.length; i++) {
        if (endsWith(list[i], ".tif") || endsWith(list[i], ".tiff")) {
            processFile(dir1, dir2, list[i]);
        }
    }
}


function processFile(dir1, dir2, file) {
	// Open straightened neurite time-series image
    open(dir1 + File.separator + file);
    print("Processing: " + dir1 + File.separator + file);
    title = getTitle();
    //open image and ROIs that already have been saved;
	roiManager("Reset");
	// Position image window and zoom for easier viewing
	setLocation(200,250);
	run("In [+]");  // zooms in once
	run("In [+]");  // zooms in a second time
	// Apply smoothing to reduce noise prior to kymograph generation
	run("Smooth", "stack");
	// Get image dimensions
	width = getWidth();
	height = getHeight();
	print(width);
	print(height);
	
	// Use full straightened neurite height as the sampling width
	run("Line Width...", "line=" + height);
	
	// Draw a horizontal line through the centre of the straightened neurite
	y = height / 2;
	makeLine(0, y, width - 1, y);
	// Generate kymograph using KymographBuilder plugin
	run("KymographBuilder", "input=" + title);
	// Save kymograph
	kymoTitle = getTitle();
	selectWindow(kymoTitle);
	saveAs("Tiff", resultsDir + replace(kymoTitle, ".tif", "") + "_kymograph.tif");

	// ------------------------------------------------------------------
	// Manual mitochondrial track annotation
	// ------------------------------------------------------------------

	// Enhance contrast for easier track tracing
	run("Enhance Contrast", "saturated=0.35");
	counterTrack = roiManager("count");
	trackNo=0;
	// Determine last track number if ROIs already exist
	if (roiManager("Count")>0){
		roiManager("Select",roiManager("Count")-1)
		trackNo=substring(Roi.getName,lengthOf(Roi.getName)-3,lengthOf(Roi.getName));
		trackNo=parseFloat(trackNo);
	}
	// Ask user whether they wish to annotate tracks
	state = getBoolean("Do you want to add a track?");
	while (state==1) {
		trackNo = trackNo + 1;
		// User manually traces mitochondrial trajectory
		setTool("polyline");
		getLine(x1, y1, x2, y2, lineWidth);
		waitForUser("Draw a track and press OK");
		// Add track ROI to ROI Manager
		roiManager("add");
		roiManager("Select",roiManager("count")-1);
		
		// Rename tracks sequentially
		if (trackNo<10){
		roiManager("Rename","track" + "00"+toString(trackNo));
		}
		if (trackNo>=10 && counterTrack<100){
		roiManager("Rename","track" + "0"+toString(trackNo));	
		}
		if (trackNo>=100){
		roiManager("Rename","track"+toString(trackNo));	
		}
		state = getBoolean("Do you want to add a track?");
	}
	// Allow manual inspection and deletion of incorrectly traced tracks
	if (state==0) {
		setOption("Show All",true);
		inspect=getBoolean("Do you want to remove tracks?");
		if (inspect==1){
			waitForUser("Select a track in ROI manager and press -- Delete -- press OK when done");
		}	
	} 

	// ------------------------------------------------------------------
	// Remove duplicate track ROIs
	// ------------------------------------------------------------------

	count=roiManager("count"); 
	removedTracks=newArray();
	for (i=0;i<count-1;i++){
		roiManager("Select",i);
		getSelectionCoordinates(x, y);
		prevTrackX=newArray(x.length);
		prevTrackY=newArray(x.length);
		for (j=0;j<x.length;j++){
				prevTrackX[j]=x[j];
				prevTrackY[j]=y[j];
			}
		n=i+1;
		for (n=i+1;n<count;n++){
			roiManager("Select",n);
			getSelectionCoordinates(x, y);
			nextTrackX=newArray(x.length);
			nextTrackY=newArray(x.length);
			for (j=0;j<x.length;j++){
				nextTrackX[j]=x[j];
				nextTrackY[j]=y[j];
			}
			// Compare coordinate arrays to identify duplicate tracks
			if (prevTrackX.length==nextTrackX.length){
				j=0;
				while (j<x.length-1 && prevTrackX[j]==nextTrackX[j] && prevTrackY[j]==nextTrackY[j]){
					j++;
				}
				if (j==x.length-1){
					removedTracks=Array.concat(removedTracks,n);
				}
			}
		}
	}
	// Delete duplicate tracks
	if (removedTracks.length>0){
	roiManager("Select",removedTracks);
	roiManager("Delete");
	}
	
	print("Number of duplicate Tracks removed: ",removedTracks.length);
	print("\n");
	
	// ------------------------------------------------------------------
	// Quality control: identify tracks containing horizontal segments
	// ------------------------------------------------------------------
	name = File.nameWithoutExtension;
	fid=File.open(outputInfo+"CheckTracks_"+name+".txt");
	index=newArray();
	for (i=0;i<roiManager("Count");i++){
		roiManager("Select",i);
		getSelectionCoordinates(x,y);
	
		// Check whether any consecutive points have identical Y coordinates
		for (j=0;j<y.length-1;j++){
			if (y[j+1]==y[j]){
				index=Array.concat(index,Roi.getName);
				j=y.length-1;
			}
		}
		
	}
	// Report tracks requiring inspection
	if (index.length>0){
		print(fid,name);
		print(fid, "these tracks contain horizontal lines, please correct these tracks");
		for (j=0;j<index.length;j++){
			print(fid,index[j]);	
		}
	
		print(name);
		print("these tracks contain horizontal lines, please correct these tracks");
		for (j=0;j<index.length;j++){
			print(index[j]);	
		}
	}
	// Report if no problematic tracks are found
	if (index.length==0){
		print(fid,"None of the tracks contain horizontal lines");
	}
	File.close(fid);
	
	// Save all mitochondrial track ROIs
	count=roiManager("count"); 
	array=newArray(count); 
	for(i=0; i<count;i++) { 
	  array[i] = i; 
	}
	roiManager("Select", array); 
	// Save track ROIs for downstream trafficking analysis
	roiManager("Save", outputROI + name + "_tracks.zip");
	roiManager("Deselect");
	setOption("Show All",true);
	close("*");
}

exit("Done");
	