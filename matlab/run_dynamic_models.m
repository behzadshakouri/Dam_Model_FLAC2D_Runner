function run_dynamic_models(varargin)
%RUN_DYNAMIC_MODELS Stage and run dynamic FLAC2D realizations.
% See docs/DYNAMIC_WORKFLOW.md for the project layout and template tokens.
% Example: run_dynamic_models('ProjectRoot','X:\project', ...
%   'ModelPrefix','Dam','RunIndices',1:10,'MotionMode','fixed', ...
%   'FixedMotionFile','motion.his','DryRun',true)

p = inputParser;
addParameter(p,'ProjectRoot','',@isText);
addParameter(p,'FlacExecutable','',@isText);
addParameter(p,'ModelPrefix','Dam',@isText);
addParameter(p,'TemplateName','Dam',@isText);
addParameter(p,'RunIndices',[],@(x)isnumeric(x)&&isvector(x));
addParameter(p,'MotionMode','fixed',@(x)any(strcmpi(char(x),{'fixed','per-run'})));
addParameter(p,'FixedMotionFile','',@isText);
addParameter(p,'MotionPattern','GM%d.his',@isText);
addParameter(p,'TimeStepPattern','dt%d.txt',@isText);
addParameter(p,'UseTimeStep',false,@isFlag);
addParameter(p,'UseRealizationFiles',false,@isFlag);
addParameter(p,'UsePressureFiles',false,@isFlag);
addParameter(p,'PressurePointAnchor','',@isText);
addParameter(p,'PressureLineAnchor','',@isText);
addParameter(p,'DoneFile','dynamic.sav',@isText);
addParameter(p,'PollSeconds',10,@(x)isnumeric(x)&&isscalar(x)&&x>0);
addParameter(p,'MaxWaitSeconds',Inf,@(x)isnumeric(x)&&isscalar(x)&&x>0);
addParameter(p,'OverwriteExistingRunFolders',false,@isFlag);
addParameter(p,'DryRun',false,@isFlag);
parse(p,varargin{:});
c = p.Results;
c.ProjectRoot = char(c.ProjectRoot);
if isempty(c.ProjectRoot) || ~isfolder(c.ProjectRoot)
    error('ProjectRoot must name an existing project directory.');
end
if ~c.DryRun && (~isfile(c.FlacExecutable))
    error('FlacExecutable must name an existing executable.');
end
if isempty(c.RunIndices) || any(~isfinite(c.RunIndices)) || ...
        any(c.RunIndices<1) || any(c.RunIndices~=fix(c.RunIndices)) || ...
        numel(unique(c.RunIndices))~=numel(c.RunIndices)
    error('RunIndices must be a nonempty vector of unique positive integers.');
end
templateDir = fullfile(c.ProjectRoot,'Templates');
modelsDir = fullfile(c.ProjectRoot,'Models');
templateDat = fullfile(templateDir,[char(c.TemplateName) '.dat']);
templatePrj = fullfile(templateDir,[char(c.TemplateName) '.prj']);
requireFile(templateDat); requireFile(templatePrj);
if ~isfolder(modelsDir), mkdir(modelsDir); end

for runId = c.RunIndices(:)'
    runDir = fullfile(modelsDir,sprintf('%s_%d',char(c.ModelPrefix),runId));
    if isfolder(runDir)
        if ~c.OverwriteExistingRunFolders
            error('Run directory already exists: %s',runDir);
        end
        rmdir(runDir,'s');
    end
    mkdir(runDir);
    try
        stageRun(c,runId,templateDir,templateDat,templatePrj,runDir);
        if ~c.DryRun
            launchAndWait(c,runDir);
        end
    catch ME
        fprintf(2,'Run %d stopped; staged files retained in %s\n',runId,runDir);
        rethrow(ME);
    end
    fprintf('Run %d %s: %s\n',runId,ternary(c.DryRun,'staged','completed'),runDir);
end
end

function stageRun(c,id,templateDir,templateDat,templatePrj,runDir)
% Keep the project file name expected by FLAC; all outputs stay in runDir.
copyfile(templatePrj,fullfile(runDir,[char(c.TemplateName) '.prj']));
items = dir(templateDir);
for j=1:numel(items)
    if items(j).isdir, continue; end
    name = items(j).name;
    [~,~,ext] = fileparts(name);
    if ismember(lower(ext),{'.fis','.ini','.his'})
        copyfile(fullfile(templateDir,name),fullfile(runDir,name));
    end
end
dat = fileread(templateDat);
if c.UseRealizationFiles
    name = sprintf('RVs%d.fis',id);
    copyRequired(fullfile(c.ProjectRoot,'RVs_fis',name),runDir);
    dat = replaceRequired(dat,'{{RV_FILE}}',name);
end
if c.UsePressureFiles
    if isempty(c.PressurePointAnchor) || isempty(c.PressureLineAnchor)
        error('Pressure command anchors must be supplied for pressure files.');
    end
    names = {sprintf('pp%d.fis',id),sprintf('pressure%d.fis',id), ...
             sprintf('pp%d.txt',id),sprintf('pressure%d.txt',id)};
    for j=1:numel(names)
        copyRequired(fullfile(c.ProjectRoot,'Pressure',names{j}),runDir);
    end
    point = strtrim(fileread(fullfile(runDir,names{3})));
    line = strtrim(fileread(fullfile(runDir,names{4})));
    dat = replaceRequired(dat,char(c.PressurePointAnchor),point);
    dat = replaceRequired(dat,char(c.PressureLineAnchor),line);
end
if strcmpi(char(c.MotionMode),'fixed')
    motion = char(c.FixedMotionFile);
    if isempty(motion), error('FixedMotionFile is required in fixed mode.'); end
    copyRequired(fullfile(c.ProjectRoot,'Motions',motion),runDir);
else
    motion = sprintf(char(c.MotionPattern),id);
    copyRequired(fullfile(c.ProjectRoot,'Motions',motion),runDir);
end
if contains(dat,'{{MOTION_FILE}}')
    dat = strrep(dat,'{{MOTION_FILE}}',motion);
elseif strcmpi(char(c.MotionMode),'per-run')
    error('Template must contain {{MOTION_FILE}} in per-run mode.');
end
if c.UseTimeStep
    name = sprintf(char(c.TimeStepPattern),id);
    path = fullfile(c.ProjectRoot,'TimeSteps',name);
    requireFile(path);
    copyfile(path,fullfile(runDir,name));
    dat = replaceRequired(dat,'{{TIME_STEP}}',strtrim(fileread(path)));
end
if ~isempty(regexp(dat,'\{\{[A-Z_]+\}\}','once'))
    error('Template still contains an unresolved input token.');
end
writeText(fullfile(runDir,[char(c.TemplateName) '.dat']),dat);
end

function launchAndWait(c,runDir)
% .NET gives us the exact child process; never terminate unrelated FLAC jobs.
info = System.Diagnostics.ProcessStartInfo(char(c.FlacExecutable));
info.WorkingDirectory = runDir;
info.UseShellExecute = true;
proc = System.Diagnostics.Process.Start(info);
if isempty(proc), error('FLAC did not start for %s',runDir); end
done = fullfile(runDir,char(c.DoneFile));
started = tic;
while ~isfile(done)
    if proc.HasExited
        error('FLAC exited before creating %s',done);
    end
    if toc(started)>c.MaxWaitSeconds
        if ~proc.HasExited, proc.Kill(); end
        error('Timed out waiting for %s',done);
    end
    pause(c.PollSeconds);
end
pause(1); % Allow the completion save to close before stopping the process.
if ~proc.HasExited, proc.Kill(); end
end

function dat = replaceRequired(dat,token,value)
if ~contains(dat,token), error('Template token/anchor missing: %s',token); end
dat = strrep(dat,token,value);
end
function copyRequired(src,dst)
requireFile(src);
copyfile(src,fullfile(dst,extractName(src)));
end
function name = extractName(path)
[~,base,ext] = fileparts(path); name = [base ext];
end
function requireFile(path)
if ~isfile(path), error('Required input not found: %s',path); end
end
function writeText(path,value)
fid = fopen(path,'w');
if fid<0, error('Cannot write %s',path); end
closer = onCleanup(@()fclose(fid));
fprintf(fid,'%s',value);
end
function result = ternary(test,a,b)
if test, result=a; else, result=b; end
end
function yes = isText(x)
yes = ischar(x)||isstring(x);
end
function yes = isFlag(x)
yes = islogical(x)||(isnumeric(x)&&isscalar(x)&&ismember(x,[0 1]));
end
