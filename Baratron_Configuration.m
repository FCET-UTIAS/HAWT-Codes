function [v_fs_offset,fs_Baratron,ts_Baratron,T,PT_e]=Baratron_Calibration

%---------------------------------------------------------------------------
% Function to measure the zero offset of the Baratron pressure transducer
%
% Description: Prompts the user to set the Baratron valves to ZERO, then
% records the Baratron voltage for 30 s at 4000 Hz and takes the mean as the
% zero offset voltage (v_fs_offset). The user is then prompted to restore the
% valve. The result is saved with the whole workspace (including v_fs_offset,
% the raw trace PT_e and the temperature T) to a time-stamped .mat file in
% the BaratronCalibration folder; older BaratronCalibration_*.mat files in
% that folder are first moved into its Legacy subfolder (the Legacy folder
% must already exist, and the result of the move is not checked). The offset
% is subtracted from the Baratron voltage before the gain is applied, e.g.
% (PT_e - v_fs_offset)*gain, in AWT_Control_Integrated_func and
% AWTspeedMeasurementFunc.
%
% INPUTS: N/A (the user is prompted to zero and restore the Baratron valves)
% OUTPUTS: v_fs_offset  - Baratron zero offset voltage (V)
%          fs_Baratron  - sampling frequency used (Hz), 4000
%          ts_Baratron  - sampling time used (s), 30
%          T            - air temperature measured by Meas_T_PS (deg C)
%          PT_e         - raw Baratron voltage samples (V)
%          Also saves I:\ExCamp1\CalibrationData\BaratronCalibration\
%          BaratronCalibration_<mm-dd-yyyy_HH-MM>.mat
%
% FUNCTIONS: (functions this function uses)
%   Meas_T_PS   - reads the air temperature and the Baratron voltage with the
%                 DAQ for the given sampling frequency and time
%   Folder added to the path:
%     I:\ExCamp1\Subfunctions
%   Called by: mainZOCmeas / ZOC_Measurement when "Y" is chosen for the
%              Baratron offset correction
%
% HISTORY: 
% 
%---------------------------------------------------------------------------
    
    fs_Baratron = 4000;
    ts_Baratron = 30;
    addpath("I:\ExCamp1\Subfunctions")
    input('Set the valves to ZERO. Press any key to continue');
    pause(0.5)
    disp('BEGIN Pressure Transducer Offset. Wait 30 seconds')
    [T,PT_e] = Meas_T_PS(fs_Baratron, ts_Baratron);
    v_fs_offset = mean(PT_e);
    disp(['    Initial offset voltage: ' num2str(v_fs_offset,'%10.5f') ' V']);
    disp('END Pressure Trasnsducer Offset -----------------------------------')
    disp('-------------------------------------------------------------------')
    input('Restore the Baratron valve and press any key to continue...')
    
    date_time = datestr(now,'mm-dd-yyyy_HH-MM');

    filename = strcat('BaratronCalibration_' ,date_time);
    OldPath=cd("I:\ExCamp1\CalibrationData\BaratronCalibration");
    status=movefile(strcat('BaratronCalibration_*'), 'Legacy');
    save(strcat(filename,'.mat'));
    cd(OldPath);
    
    disp(strcat("The baratron offset is ",num2str(v_fs_offset),' V.'))
    disp("Make sure to update AWT_Control_Integrated_func.mat")
end
