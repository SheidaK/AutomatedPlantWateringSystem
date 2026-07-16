%-------------------------------------------------------------------------
% By: Sheida Khodabakhshian Khansari
% Major Project EECS 1011 - Automated Plant Care System
% External Library References:
% 1 - Adafruit/DHTxx: Eric Prandovsky (2022). DHT Add-On Library for 
%     Arduino (https://www.mathworks.com/matlabcentral/fileexchange/102494
%     -dht-add-on-library-for-arduino), MATLAB Central File Exchange. 
%     Retrieved April 16, 2022.
% 2 - Servo: Add-ons with MATLAB Support Package for Arduino Hardware
%-------------------------------------------------------------------------
clear all; close all;
% Arduino board pin connections.
servo_pin = 'D9';temp_pin='D3';buzzer_pin = 'D5';LED_pin = 'D4';fan_pin='D8';
% Initializing the board, sevo motor and DHT (temperature) sensor.
a = arduino('COM4', 'Uno','Libraries', {'Servo', 'Adafruit/DHTxx'});
motor = servo(a,servo_pin, 'MinPulseDuration', 544*10^-6, 'MaxPulseDuration', 2400*10^-6);
writePosition(motor,0.45); 
tempsensor = addon(a, 'Adafruit/DHTxx', temp_pin,'DHT11'); 
% Initialize plots of soil moisture, light intesnity and temperature data.
fig = figure(1);
subplot(3,1,1);
h1 = animatedline('Marker','o');
title('Time (live) vs Soil Moisture Sensor Voltage');
xlabel('time [s]');
ylabel('Soil Moisture [V]');
subplot(3,1,2);
h2 = animatedline('Marker','o');
title('Time (live) vs Light Sensor Voltage');
xlabel('time [s]');
ylabel('Light intensity [V]');
subplot(3,1,3);
h3 = animatedline('Marker','o');
title('Time (live) vs Temperature(Celcius)');
xlabel('time [s]');
ylabel('Temperature [Celcius]');
% Thresholds for soil moisture,temperature and light sensors.
soil_threshold = 2.6;
temp_threshold= 24.6;
light_threshold= 4;
stop = false;
tic
while ~stop
    % Read voltage of the soil moisture and light sensor and change 
    % servo positon as needed.
    moistureLightLvl(a,h1,h2,toc,soil_threshold,light_threshold,motor);
    % Read the temperature and turn on the fan when temperature is above 
    % threshold. When turning the fan on or off, turn the buzzer on for
    % 0.5 second to alert users. Keep the LED on while the fan is working. 
    tempC = readTemperature(tempsensor);
    subplot(3,1,3);
    addpoints(h3,toc,tempC)
    if(tempC > temp_threshold)
        fprintf(" This temperature is too high! Fan will be turned on.\n"); 
        writePWMDutyCycle(a,buzzer_pin,0.33);pause(0.5);
        writeDigitalPin(a,buzzer_pin,0);
    elseif(tempC < 10)
        % If temperature is below certain threshold, the buzzer will
        % alert the user for 1 min to remove the plant from cold environment.
        fprintf(" This temperature is too low!\n");  
        writePWMDutyCycle(a,buzzer_pin,0.33);pause(60);
        writeDigitalPin(a,buzzer_pin,0);
    else
        fprintf("Temperature is in the optimal range!\n");
    end
    % When temperature is above threshold, turn on fan and keep it 
    % on until temperature reaches threshold or below it. 
    while(tempC > temp_threshold) && ~stop
        writeDigitalPin(a, LED_pin, 1); % turn the LED on.
        writeDigitalPin(a, fan_pin, 1); % turn the fan on.
        tempC= readTemperature(tempsensor); % keep checking temperature
        subplot(3,1,3);
        addpoints(h3,toc,tempC);
        if(tempC <= temp_threshold)
            % Turn the buzzer on for 0.5 seconds to signal that fan will be
            %turned off.
            writePWMDutyCycle(a,buzzer_pin,0.33);pause(0.5);
            writeDigitalPin(a,buzzer_pin,0);
            fprintf("Temperature is now in the optimal range, " + ...
                "fan will be turned off.\n");
        end
        moistureLightLvl(a,h1,h2,toc,soil_threshold,light_threshold,motor);
        %Check to see if the program has been terminated manually by the button.
        stop = cancel(a,motor,stop,LED_pin,fan_pin);
    end
    writeDigitalPin(a, LED_pin, 0); %turn off the LED.
    writeDigitalPin(a, fan_pin, 0);%turn off the fan.
    %Check to see if the program has been terminated  manually.
    stop = cancel(a,motor,stop, LED_pin,fan_pin);
end
%----Local functions ----------------------------------------------------
%This function reads the soil moisture and light intensity levels
%from the sensors, plots them and waters the plant and closes or opens the
%shade accordingly.
function moistureLightLvl(a,h1,h2,t,soil_threshold,light_threshold,motor)
    water_pin = 'D2';moisture_pin = 'A1';light_pin='A0';
    figure(1)
    soilMoisture = readVoltage(a,moisture_pin);
    subplot(3,1,1);
    addpoints(h1,t,soilMoisture)
    %Pump in water for 1 second if the soil moisture level is above 
    % threshold.
    if soilMoisture > soil_threshold
        fprintf("Dry soil!\n");
        writeDigitalPin(a,water_pin,1);pause(1);
        writeDigitalPin(a,water_pin,0);
    else
        fprintf("Plant is not thirsty!\n")
    end
    lightLevel = readVoltage(a,light_pin);
    subplot(3,1,2);
    addpoints(h2,t,lightLevel)
    % If the light intensity is  above threshold, pull the shade over
    % the plant. If light intesity is low but moisture level is high
    % suggesting it is raining, pull the shade to prevent over-watering. 
    % If lightLevel <0, display error message. Else, remove the shade.
    if lightLevel > 0 && lightLevel < light_threshold 
        if soilMoisture < 1
            fprintf("Light intensity is optimal. However it is raining!" + ...
            "shades will open to prevent over-watering.\n");
            writePosition(motor,0);
        else
            fprintf("Optimal light intensity!\n");
            writePosition(motor,0.45);
        end
    elseif lightLevel >= light_threshold
        fprintf("Light intensity is too high for plant!\n");
        writePosition(motor,0);
    else
        fprintf("Error in sensor reading! \n");
    end   
end
%This function checks to see if the program has been terminated manually 
%and changes the value of stop to true if so. 
function [stop]=cancel(a,motor,stop,LED_pin,fan_pin)
    button_pin = 'D6';
    button = readDigitalPin(a,button_pin);
    if(button)
        writeDigitalPin(a, LED_pin, 0); % turn off the LED.
        writePosition(motor,0.45); % remove the shade.
        writeDigitalPin(a, fan_pin, 0); % turn off the fan.
        stop = true;
    end
end