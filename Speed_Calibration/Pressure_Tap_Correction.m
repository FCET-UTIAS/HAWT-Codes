%---------------------------------------------------------------------------
% TunnelSpeedCalib_FindAR - Script to find the contraction area ratio (AR)
% that makes the pressure-system speed calibration match the pitot calibration
%
% Description: Loads a pressure-system calibration file (speed calculated
% from the contraction pressure drop with its own AR) and a pitot tube
% calibration file (reference speed). The pressure drop at each test voltage
% is recovered from the pressure-system speeds, dP = u^2*rho*(1-AR_loaded^2)/2,
% then the speed is recalculated with the trial AR entered by the user,
% u = sqrt(2*dP/(rho*(1-AR^2)))*AR_nozzle. A straight line is fitted to the
% first nine test voltages for both the pitot and the recalculated speeds and
% both are plotted against voltage. The first trial AR is set in the script
% (0.6). The user inspects the plot and answers "Save? [Y/N]": Y saves
% CalculatedAR_<date>.mat (after moving the older CalculatedAR_* files to the
% Legacy folder) and ends; N asks for a "New AR:" and goes back to
% recalculate and plot with it. The match is judged by eye; nothing is changed
% automatically.
%
% INPUTS: Prompted: the pressure-system calibration file, the pitot
%         calibration file, "Save? [Y/N]" after each plot, and a "New AR:"
%         (0 <= AR < 1) after each N. Set in the script: the first trial AR
%         (0.6) and AR_nozzle (1 for the open-jet nozzle / second
%         contraction).
% OUTPUTS: AR (accepted area ratio), Cal_coef (voltage vs speed fit from the
%          pitot calibration), saved to
%          G:\ExCamp1\CalibrationData\TunnelSpeedCalibration\
%          CalculatedAR_<mm-dd-yyyy_HH-MM>.mat along with V_test, the pitot and
%          recalculated speeds, AR_nozzle and the two source file names
%
% FUNCTIONS: (functions this script uses)
%   No custom functions; uses uigetfile, polyfit, plotting and file commands.
%   Data files loaded:
%     U_calib_pressure_system_*.mat - from TunnelSpeedCalib_PressureSystem
%                                     (mean_u_fs, rho_air, AR, V_test)
%     U_calib_pitot_tube_*.mat      - from TunnelSpeedCalib_Pitot (mean_u_fs,
%                                     V_test, Cal_coef)
%   Used afterwards by: AWT_Control_Integrated_func (loads Cal_coef, AR)
%
% HISTORY: 
%   December 2026 - loop: first trial AR set in the script; "Save? [Y/N]"
%                   after each plot; N asks for a "New AR:" and repeats. The
%                   trial AR variable is now called AR (was AR_new) and is
%                   saved as AR only (AWT_Control_Integrated_func must load
%                   AR instead of AR_new); the two
%                   files are loaded into separate structs so the second load
%                   no longer overwrites rho_air, V_test, mean_u_fs, Cal_coef
%                   and date_time of the first; the saved date is the time of
%                   saving
% 
%---------------------------------------------------------------------------

%% Load the two calibration files
calFolder = 'G:\ExCamp1\CalibrationData\TunnelSpeedCalibration';
OldPath = cd(calFolder);

[pressFile, ~] = uigetfile(fullfile(calFolder,'U_calib_pressure_system_*.mat'), 'Select the pressure system calibration file');
[pitotFile, ~] = uigetfile(fullfile(calFolder,'U_calib_pitot_tube_*.mat'), 'Select the pitot tube calibration file');
if isequal(pressFile,0) || isequal(pitotFile,0)
    cd(OldPath); error('A calibration file was not selected.');
end
P = load(pressFile);   % pressure system: mean_u_fs, rho_air, AR (the AR used there), V_test
Q = load(pitotFile);   % pitot: mean_u_fs, V_test, Cal_coef
if numel(P.V_test) ~= numel(Q.V_test)
    cd(OldPath); error('The two files have a different number of test voltages.');
end
V_test = Q.V_test;
mean_u_pitot = Q.mean_u_fs;
Cal_coef = Q.Cal_coef;          % voltage vs speed fit of the pitot calibration

% Pressure drop recovered from the pressure-system speeds and the AR used there
dP = P.mean_u_fs.^2 .* P.rho_air * (1 - P.AR^2) / 2;

AR_nozzle = 1;  % This is for the open-jet nozzle (second contraction)
% AR_nozzle = (0.874/0.6)^2;

%% Loop: try an AR, plot, and accept or try again
AR = 0.6;   % first trial AR (the AR used in the pressure system file is P.AR). Edit if needed
accepted = false;
while ~accepted

    % Speed recalculated with the trial AR
    v_expected = (dP*2./P.rho_air/(1 - AR^2)).^0.5 * AR_nozzle;
    InvCal_coef_taps  = polyfit(V_test(1:9), v_expected(1:9), 1);
    InvCal_coef_pitot = polyfit(V_test(1:9), mean_u_pitot(1:9), 1);
    disp(['  RMS difference between the two speeds (points 1-9): ' ...
        num2str(sqrt(mean((v_expected(1:9)-mean_u_pitot(1:9)).^2)),'%.3f') ' m/s'])

    figure(1); clf
    plot(V_test, mean_u_pitot, 'o', V_test, v_expected, 's', 'LineWidth', 2);
    hold on
    plot(0:1:10, InvCal_coef_taps(1)*(0:1:10) + InvCal_coef_taps(2), 'color', [0.8500 0.3250 0.0980]);
    plot(0:1:10, InvCal_coef_pitot(1)*(0:1:10) + InvCal_coef_pitot(2), 'color', [0 0.4470 0.7410]);
    hold off
    xlabel('Voltage input [V]');
    ylabel('Velocity [m/s]');
    title(['Trial AR = ' num2str(AR)]);
    legend('Pitot tube measurement', 'Pressure taps measurement', 'Pressure taps fit (1:9)', 'Pitot fit (1:9)', 'Location', 'best');
    drawnow

    % Inspect the plot, then save (Y) or try another AR (N)
    answer = '';
    while ~any(strcmpi(answer,{'Y','N'}))
        answer = input('Save? [Y/N]: ','s');
    end
    if strcmpi(answer,'Y')
        accepted = true;
    else
        newAR = [];
        while ~(isnumeric(newAR) && isscalar(newAR) && newAR >= 0 && newAR < 1)
            newAR = input('New AR: ');
            if ~(isnumeric(newAR) && isscalar(newAR) && newAR >= 0 && newAR < 1)
                disp('AR must be a number from 0 up to (but not including) 1.')
            end
        end
        AR = newAR;
    end
end

%% Save the accepted AR
date_time = datestr(now,'mm-dd-yyyy_HH-MM');
status = movefile('CalculatedAR_*.mat', 'Legacy');   % the Legacy folder must already exist
save(strcat('CalculatedAR_', date_time, '.mat'), 'AR', 'Cal_coef', 'V_test', ...
    'mean_u_pitot', 'v_expected', 'AR_nozzle', 'pressFile', 'pitotFile');
cd(OldPath)
disp(['Completed and saved. Accepted AR = ' num2str(AR)])
