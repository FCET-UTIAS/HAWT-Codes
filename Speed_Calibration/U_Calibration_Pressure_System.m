%---------------------------------------------------------------------------
% U_Calibration_Pressure_System - Script to calibrate the tunnel speed
% (voltage to speed) with the Baratron contraction pressure drop
%
% Description: Steps the tunnel through the test voltages in V_test. At each
% voltage it waits 20 s for the flow to settle, measures the Baratron voltage
% for 30 s at 4000 Hz, converts it to the contraction pressure drop q with the
% zero offset subtracted and the 100 torr gain, and calculates the speed
% u = sqrt(2*|q|/(rho*(1-AR^2)))*sign(q) (contraction method; the sign is kept
% so speeds near zero can go slightly negative). The mean and standard
% deviation of the speed at each voltage are stored. A straight line
% voltage = Cal_coef(1)*speed + Cal_coef(2) is fitted to all test voltages,
% the calibration curve is plotted, and the .mat file (which includes AR and
% Cal_coef, loaded later by the measurement scripts) and .fig are saved to the
% TunnelSpeedCalibration folder after the older U_calib_pressure_system_*
% files are moved to its Legacy folder (the Legacy folder must already
% exist). AR is set in the script (the value used is the last AR line, 0.36;
% the 0.87^2 line above it is overwritten) and is a calibration constant:
% the speeds measured later with the contraction method use the AR saved here.
% The Baratron zero offset is loaded from a saved Baratron calibration file
% chosen by the user. The date and age of that zero are displayed and the user
% confirms (Y/N) that it is recent enough; if N, a new zero is taken with
% Baratron_Calibration.
%
% INPUTS: Prompted: atmospheric pressure (kPa), confirmation that the Baratron
%         is in 100 torr and that the tunnel is off, the Baratron calibration
%         file, and whether its zero is recent enough (Y/N). Set in the
%         script: V_test, ts_Baratron, fs_Baratron, AR.
% OUTPUTS: Cal_coef (slope and intercept of voltage vs speed), AR, mean_u_fs
%          and std_u_fs (speed at each test voltage), the calibration curve
%          figure, and the files U_calib_pressure_system_<mm-dd-yyyy_HH-MM>.mat
%          (whole workspace) and .fig saved to
%          G:\ExCamp1\CalibrationData\TunnelSpeedCalibration
%
% FUNCTIONS: (functions this script uses)
%   Called directly by the script:
%     Baratron_Calibration  - measures and saves a new Baratron zero offset;
%                             called only when the loaded zero is rejected
%     AWT_Control_on        - turns the tunnel on
%     AWT_Control_setVref   - sets the motor controller voltage reference to
%                             each test voltage
%     Meas_T_PS             - reads the air temperature and the Baratron
%                             voltage with the DAQ
%     fluid_prop            - air density and viscosity from temperature and
%                             pressure (mmHg)
%     AWT_Control_off       - slows down and shuts off the tunnel (called with
%                             the last test voltage)
%   Folders added to the path:
%     ..\..\CalibrationData, ..\..\ConfigurationData, ..\..\Subfunctions,
%     ..\..\AWTcontrol
%   Data files loaded:
%     Baratron calibration .mat - chosen with uigetfile; contains v_fs_offset
%                                 (and date_time when saved by
%                                 Baratron_Calibration)
%
% HISTORY: 
%   December 2026 - Baratron zero date and age displayed with a Y/N prompt;
%                   N takes a fresh zero with Baratron_Calibration
% 
%---------------------------------------------------------------------------

%% Caliibration file for tunnel speed
clear all; clc;

addpath(genpath('..\..\CalibrationData')) % Add all relevant folders
addpath(genpath('..\..\ConfigurationData'))
addpath(genpath('..\..\Subfunctions'))
addpath(genpath('..\..\AWTcontrol'))

%% change these
V_test   = linspace(1,10,10);      % test voltages (volt increments for calibration 
P_atm_in = input('    Atmospheric Pressure [kPa]: ');                    % atmospheric pressure [kPa]
ts_Baratron = 30;       % Sampling time
fs_Baratron = 4000;     % Sampling rate

Cal_coef=[10/50];
%% Do not change these

AR = 0.87^2;
AR = 0.36;

P_atm = P_atm_in*1e3*0.0075;   % in mmHg
% P_atm = 746.5;

disp('    Make sure the Baratron is in 100 Torr and press Enter to continue...')
pause;
range = 100;                      % range of pressure transducer, 10 or 100 torr
P_gain_fs = 133.322*range/10;    % for MKS 120AD on desired torr range, 10V range

input('Confirm that the tunnel is off')

%% SECTION *: Initial Pressure Transducer Offset
disp("Choose baratron calibration file")
[BaratronCalibrationFileName, BaratronCalibrationPath] = uigetfile("..\..\CalibrationData\BaratronCalibration");
S = load(fullfile(BaratronCalibrationPath, BaratronCalibrationFileName));
v_fs_offset = S.v_fs_offset;

% ===== BARATRON ZERO AGE CHECK: START =====
% When was this offset measured? Prefer the time saved inside the file,
% otherwise use the file's modified date.
if isfield(S,'date_time')
    zeroTime = datetime(S.date_time,'InputFormat','MM-dd-yyyy_HH-mm');
else
    zeroTime = datetime(dir(fullfile(BaratronCalibrationPath, BaratronCalibrationFileName)).datenum,'ConvertFrom','datenum');
end
age_h = hours(datetime('now') - zeroTime);
disp(['Baratron offset file: ' BaratronCalibrationFileName])
disp(['  Offset = ' num2str(v_fs_offset,'%10.5f') ' V, measured ' char(zeroTime) ' (' num2str(age_h,'%.1f') ' h ago)'])

% Let the user decide whether this zero is recent enough
answer = '';
while ~any(strcmpi(answer,{'Y','N'}))
    answer = input('Is this Baratron zero recent enough to use? [Y/N]: ','s');
end
if strcmpi(answer,'N')
    disp('Taking a fresh Baratron zero ...')
    v_fs_offset = Baratron_Calibration;   % prompts you to zero and restore the valves, and saves the new file
end
% ===== BARATRON ZERO AGE CHECK: END =====

tic;        % Start the stopwatch timer
%%

disp('Turning on AWT');
AWT_Control_on;
pause(5);
for i = 1:length(V_test)

    AWT_Control_setVref(V_test(i));
    disp(['Adjusting AWT to ' num2str(V_test(i),'%5.2f') 'V']);
    pause(20);
    
    [T(i), v(:,i)] = Meas_T_PS(fs_Baratron, ts_Baratron);
    [rho_air(i), visc_air, rho_w, g] = fluid_prop(T(i), P_atm);   % determine fluid properties
    
    q_fs(:,i) = (v(:,i) - v_fs_offset)* P_gain_fs;
%     u_fs(:,i) = sqrt(2/rho_air(i)*abs(q_fs(:,i))).*(q_fs(:,i)./abs(q_fs(:,i))); 
    u_fs(:,i) = sqrt(abs(2*q_fs(:,i)/(rho_air(i)*(1 - AR^2)))).*(q_fs(:,i)./abs(q_fs(:,i)));       % Negative q_fs appears when the velocity is close to 0 and allowing the negative values in the result can better recover the ZERO velocity
    mean_u_fs(i) = mean(u_fs(:,i));
    std_u_fs(i) = std(u_fs(:,i));
    disp(['u_fs = ' num2str(mean_u_fs(i)) ' m/s']);
    
    time(i) = toc;
%     pdiff(:,i) = q_fs;
%     keyboard
        
end

% Slow down AWT before shutoff
AWT_Control_off(V_test(i));

time_final = toc;       % Read the final time after the final offset measurement

%%
Cal_coef = polyfit(mean_u_fs,V_test,1);

figure
date_time = datestr(now,'mm-dd-yyyy_HH-MM');
errorbar(V_test, mean_u_fs, std_u_fs,'.-');
xlabel('Voltage (V)');
ylabel('Freestream velocity (m/s)');
title('AWT freestream velocity pressure system calibration curve');
hold on
plot(Cal_coef(1)*(5:1:80)+Cal_coef(2),5:1:80)
hold off

filename = strcat('U_calib_pressure_system_' ,date_time);
OldPath=cd('G:\ExCamp1\CalibrationData\TunnelSpeedCalibration');
status=movefile(strcat('U_calib_pressure_system_*'), 'Legacy');
save(strcat(filename,'.mat'));
savefig(strcat(filename,'.fig'))
cd(OldPath)
disp('Completed and saved');
