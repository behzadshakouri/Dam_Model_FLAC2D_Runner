function test_dynamic_staging
%TEST_DYNAMIC_STAGING Exercise all three input patterns without FLAC.
addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))),'matlab'));
root = tempname;
mkdir(root);
cleanup = onCleanup(@()rmdir(root,'s')); %#ok<NASGU>
for name = {'Templates','Motions','TimeSteps','RVs_fis','Pressure'}
    mkdir(fullfile(root,name{1}));
end
write(fullfile(root,'Templates','Dam.prj'),'project');
write(fullfile(root,'Templates','Dam.dat'), ...
    'fish call {{RV_FILE}}\n{{PP_COMMAND}}\n{{PRESSURE_COMMAND}}\n{{MOTION_FILE}}');
write(fullfile(root,'Motions','IAA.his'),'8 0.01\n0\n');
write(fullfile(root,'RVs_fis','RVs2.fis'),'realization');
write(fullfile(root,'Pressure','pp2.fis'),'point');
write(fullfile(root,'Pressure','pressure2.fis'),'line');
write(fullfile(root,'Pressure','pp2.txt'),'apply pp point');
write(fullfile(root,'Pressure','pressure2.txt'),'apply pressure line');
run_dynamic_models('ProjectRoot',root,'RunIndices',2,'FixedMotionFile','IAA.his', ...
    'UseRealizationFiles',true,'UsePressureFiles',true, ...
    'PressurePointAnchor','{{PP_COMMAND}}', ...
    'PressureLineAnchor','{{PRESSURE_COMMAND}}','DryRun',true);
dat = fileread(fullfile(root,'Models','Dam_2','Dam.dat'));
assert(contains(dat,'RVs2.fis') && contains(dat,'apply pp point'));
assert(isfile(fullfile(root,'Models','Dam_2','IAA.his')));
write(fullfile(root,'Templates','Motion.dat'), ...
    'motion {{MOTION_FILE}}\ntime step {{TIME_STEP}}');
write(fullfile(root,'Templates','Motion.prj'),'project');
write(fullfile(root,'Motions','GM3.his'),'8 0.02\n0\n');
write(fullfile(root,'TimeSteps','dt3.txt'),'0.02');
run_dynamic_models('ProjectRoot',root,'TemplateName','Motion', ...
    'ModelPrefix','Motion','RunIndices',3,'MotionMode','per-run', ...
    'UseTimeStep',true,'DryRun',true);
dat = fileread(fullfile(root,'Models','Motion_3','Motion.dat'));
assert(contains(dat,'GM3.his') && contains(dat,'0.02'));
write(fullfile(root,'Templates','Scale.dat'),'motion {{MOTION_FILE}}');
write(fullfile(root,'Templates','Scale.prj'),'project');
run_dynamic_models('ProjectRoot',root,'TemplateName','Scale', ...
    'ModelPrefix','Scale','RunIndices',4,'FixedMotionFile','IAA.his', ...
    'DryRun',true);
assert(isfile(fullfile(root,'Models','Scale_4','Scale.dat')));
fprintf('Dynamic staging tests passed.\n');
end
function write(path,value)
fid=fopen(path,'w');
if fid<0, error('Could not create test file.'); end
closer=onCleanup(@()fclose(fid)); %#ok<NASGU>
fprintf(fid,'%s',sprintf(value));
end
