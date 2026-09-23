function tests = test_sheet
%TEST_SHEET Stato iniziale libero, migrazione e conservazione della memoria.
tests = functiontests(localfunctions);
end

function testDefaultAndPureHardening(testCase)
sheet = normalizeSheet();
verifyEqual(testCase, sheet.SchemaVersion, 3);
verifyEqual(testCase, sheet.Initial.Reference, 'free');
verifyEqual(testCase, sheet.Initial.Source, 'assumed');
verifyEqual(testCase, sheet.Initial.Memory, 'as-received');
verifyEqual(testCase, sheet.State.Sigma_Res, zeros(51,1));
verifyEqual(testCase, normalizeSheet(sheet), sheet);
sheet.Mat.H_iso = 0;
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Mat.H_iso, 0);
sheet.Mat.H_iso = 1000;
sheet.Mat.H_kin = 0;
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Mat.H_kin, 0);
end

function testLegendreProfilesUseActualQuadrature(testCase)
[sigma,z,modes] = initialStressProfile(6, [-100 0 0]);
d = diagnoseInitialStress(sigma, 6, 1500);
verifyTrue(testCase, d.IsBalanced);
verifyEqual(testCase, d.RMS, 44.828605170545, 'AbsTol', 1e-10);
verifyEqual(testCase, modes(end,:), [1 1 1], 'AbsTol', 1e-14);
for index = 1:3
    verifyEqual(testCase, trapz(z,modes(:,index)), 0, 'AbsTol', 1e-12);
    verifyEqual(testCase, trapz(z,z.*modes(:,index)), 0, 'AbsTol', 1e-12);
end
sheet = normalizeSheet();
sheet = rmfield(sheet, 'State');
sheet.Initial.ProfileType = 'legendre';
sheet.Initial.Coefficients = [-60 -30 -10];
sheet = normalizeSheet(sheet);
verifyEqual(testCase, sheet.State.Sigma_Res, initialStressProfile(6, [-60 -30 -10]));
verifyEqual(testCase, sheet.Defects.Sig_Long, -100, 'AbsTol', 1e-12);
verifyEqual(testCase, normalizeSheet(sheet), sheet);
end

function testAuthoritativeModernState(testCase)
sheet = normalizeSheet();
sheet.Initial.ProfileType = 'legendre';
sheet.Initial.Coefficients = [-100 0 0];
sheet.Defects.Sig_Long = -100;
actual = normalizeSheet(sheet);
% I metadati non possono rigenerare uno stato fornito, neppure se nullo.
verifyEqual(testCase, actual.State.Sigma_Res, zeros(51,1));
verifyEqual(testCase, actual.Defects.Sig_Long, 0);
verifyEqual(testCase, actual.Initial.ProfileType, 'sampled');
verifyEqual(testCase, actual.Initial.Coefficients, [0 0 0]);
sheet.State.Sigma_Res = initialStressProfile(6, [-35 15 -10]);
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State, sheet.State);
verifyEqual(testCase, actual.Initial.ProfileType, 'sampled');
verifyEqual(testCase, normalizeSheet(actual), actual);
end

function testLegacyImportAndExplicitRelease(testCase)
sheet = legacySheet();
sheet.Mat.P1 = sheet.Mat.H_iso;
sheet.Mat = rmfield(sheet.Mat, {'H_iso','Rm'});
sheet.Defects.Sig_Long = -100;
sheet.Defects.K_Trans_Geo = 0;
sheet.Defects.Sig_Trans = 0;
sheet.Defects.H_mm = 0;
sheet.Defects.I_Units = 0;
sheet.Defects.L_mm = 500;
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Mat.H_iso, 1000);
verifyEqual(testCase, actual.Mat.Rm, 450);
verifyEqual(testCase, actual.State.Sigma_Res, -100*linspace(-1,1,51)');
verifyEqual(testCase, actual.Initial.Reference, 'legacy-loaded');
verifyFalse(testCase, isfield(actual.Defects, 'L_mm'));
verifyEqual(testCase, normalizeSheet(actual), actual);
machine = struct('N',11,'P',90,'R',80,'I_in',-6,'I_out',-2);
verifyError(testCase, @() sheetToParameters(actual,machine), ...
    'Coilset:InitialStateRequiresRelease');
[released,report] = releaseSheetState(actual);
verifyEqual(testCase, released.Initial.Reference, 'free');
verifyEqual(testCase, released.Defects.K0_Geo, ...
    sheet.Defects.K0_Geo-100/(3*sheet.Mat.E), 'AbsTol', 1e-12);
verifyLessThan(testCase, report.Final.RMS, 1e-8);
verifyTrue(testCase, report.Final.IsBalanced);
verifyEqual(testCase, released.State.Eps_Pl_Final, zeros(51,1));
verifyEqual(testCase, releaseSheetState(released), released);
end

function testFreeReleaseRetainsNonlinearStressAndMemory(testCase)
sheet = legacySheet();
residual = initialStressProfile(6, [-60 0 0]);
sheet.State.Sigma_Res = residual-100*linspace(-1,1,51)';
sheet.State.Eps_Pl_Final = 0.02*ones(51,1);
sheet.State.Alpha_Final = 30*linspace(-1,1,51)';
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.Initial.Memory, 'preserved');
released = releaseSheetState(actual);
verifyEqual(testCase, released.State.Sigma_Res, residual, 'AbsTol', 1e-8);
verifyEqual(testCase, released.State.Eps_Pl_Final, sheet.State.Eps_Pl_Final);
verifyEqual(testCase, released.State.Alpha_Final, sheet.State.Alpha_Final);
verifyEqual(testCase, released.Initial.Memory, 'preserved');
end

function testPlasticMemoryIsExplicit(testCase)
sheet = normalizeSheet();
sheet.State.Eps_Pl_Final = 0.03*ones(1,51);
sheet.State.Alpha_Final = linspace(-40,40,51);
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet.Initial.Memory = 'preserved';
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State.Eps_Pl_Final, sheet.State.Eps_Pl_Final(:));
verifyEqual(testCase, actual.State.Alpha_Final, sheet.State.Alpha_Final(:));
verifyEqual(testCase, actual.State.Sigma_Res, zeros(51,1));
verifyEqual(testCase, normalizeSheet(actual), actual);
end

function testFreeReleaseUpdatesMemoryDuringReverseYield(testCase)
sheet = legacySheet();
z = linspace(-3,3,51)';
sheet.State.Sigma_Res = sheet.Mat.Sy*sign(z);
sheet.State.Sigma_Res(end) = -sheet.Mat.Sy;
[released,report] = releaseSheetState(sheet);
verifyTrue(testCase, report.Final.IsBalanced);
verifyGreaterThan(testCase, max(released.State.Eps_Pl_Final), 0);
verifyGreaterThan(testCase, max(abs(released.State.Alpha_Final)), 0);
verifyEqual(testCase, released.Initial.Memory, 'preserved');
radius = released.Mat.Sy+released.Mat.H_iso*released.State.Eps_Pl_Final;
verifyLessThanOrEqual(testCase, ...
    max(abs(released.State.Sigma_Res-released.State.Alpha_Final)-radius), 1e-8);
end

function testImportProfileAndDiagnostics(testCase)
[expected,z] = initialStressProfile(6, [-90 10 0]);
[actual,d] = importStressProfile([z,expected], 6, 1500);
verifyEqual(testCase, actual, expected);
verifyTrue(testCase, d.IsBalanced);
verifyEqual(testCase, d.Force, 1500*trapz(z,expected), 'AbsTol', 1e-12);
verifyEqual(testCase, d.Moment, 1500*trapz(z,z.*expected), 'AbsTol', 1e-12);
verifyError(testCase, @() importStressProfile([z,expected+10],6), ...
    'Coilset:UnbalancedStressProfile');
verifyError(testCase, @() importStressProfile([z,100*z],6), ...
    'Coilset:UnbalancedStressProfile');
verifyError(testCase, @() importStressProfile([flipud(z),expected],6), ...
    'Coilset:InvalidStressProfile');
verifyError(testCase, @() importStressProfile([z(1:end-1),expected(1:end-1)],6), ...
    'Coilset:InvalidStressProfile');
duplicates = [z,expected]; duplicates(2,1) = duplicates(1,1);
verifyError(testCase, @() importStressProfile(duplicates,6), 'Coilset:InvalidStressProfile');
duplicates(2,1) = NaN;
verifyError(testCase, @() importStressProfile(duplicates,6), 'Coilset:InvalidStressProfile');
end

function testRejectUnbalancedFreeState(testCase)
sheet = normalizeSheet();
sheet.Initial.Source = 'measured';
sheet.Initial.ProfileType = 'sampled';
sheet.State.Sigma_Res = -100*linspace(-1,1,51)';
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:UnbalancedInitialState');
sheet.State.Sigma_Res = 20*ones(51,1);
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:UnbalancedInitialState');
end

function testInitialYieldAdmissibility(testCase)
sheet = normalizeSheet();
sheet.State.Sigma_Res = initialStressProfile(6, [-301 0 0]);
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = legacySheet();
sheet.Defects.Sig_Long = 301;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
% Una tensione oltre Sy e' lecita con centro/raggio gia' incruditi.
sheet = normalizeSheet();
sheet.Initial.Memory = 'preserved';
sheet.State.Eps_Pl_Final = 0.04*ones(51,1);
sheet.State.Alpha_Final = initialStressProfile(6, [200 0 0]);
sheet.State.Sigma_Res = initialStressProfile(6, [540 0 0]);
actual = normalizeSheet(sheet);
verifyEqual(testCase, actual.State, sheet.State);
sheet.State.Sigma_Res = initialStressProfile(6, [541 0 0]);
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
end

function testUnsupportedPhysicsAndInvalidInputs(testCase)
sheet = normalizeSheet(); sheet.Mat.Model = 'Voce';
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:UnsupportedModel');
for name = {'K_Trans_Geo','Sig_Trans','H_mm','I_Units'}
    sheet = normalizeSheet(); sheet.Defects.(name{1}) = 0.1;
    verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:UnsupportedDefect');
end
sheet = normalizeSheet(); sheet.State.Sigma_Res = zeros(50,1);
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet(); sheet.Mat.H_iso = -1;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet(); sheet.Geo.t = NaN;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet(); sheet.State.Eps_Pl_Final(1) = -0.01;
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet(); sheet.Initial.Source = 'invented';
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
sheet = normalizeSheet(); sheet.Initial.Coefficients = [NaN 0 0];
verifyError(testCase, @() normalizeSheet(sheet), 'Coilset:InvalidSheet');
end

function testKernelParameterMapping(testCase)
sheet = normalizeSheet();
machine = struct('N',11,'P',150,'R',80,'I_in',2,'I_out',0.2);
p = sheetToParameters(sheet,machine);
verifyEqual(testCase, p.N, machine.N);
verifyEqual(testCase, p.I_out, machine.I_out);
verifyEqual(testCase, p.H_iso, sheet.Mat.H_iso);
verifyEqual(testCase, p.K0, sheet.Defects.K0_Geo);
verifyEqual(testCase, p.Initial_Sigma, sheet.State.Sigma_Res);
verifyEqual(testCase, p.Initial_Eps_Pl, sheet.State.Eps_Pl_Final);
verifyEqual(testCase, p.Initial_Alpha, sheet.State.Alpha_Final);
verifyError(testCase, @() sheetToParameters(sheet,rmfield(machine,'N')), ...
    'Coilset:InvalidMachine');
summary = formatSheetSummary(sheet);
verifyTrue(testCase, contains(summary,'Initial RMS 0 MPa'));
verifyTrue(testCase, contains(summary,'Source: assumed'));
end

function sheet = legacySheet()
sheet = rmfield(normalizeSheet(), {'SchemaVersion','Initial'});
end
