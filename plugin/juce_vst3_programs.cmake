# MIDI program change in the VST3 build.
#
# VST3 has no program-change message: the host turns one into a change of a "program change" parameter of the unit that the
# MIDI channel belongs to.  JUCE 7.0.12's wrapper declares one such parameter at most, for all channels, and none at all for a
# plug-in with a single program, so every program change from the host was dropped.  This adds to the wrapper one unit per
# MIDI channel, each with 128 programs and its own parameter, and puts a change back into the block's MIDI as the program change
# it was, on its channel and at its sample.  The sampler then does with it what the real one does (PROGRAM CHANGE, the
# receive channels, multi mode).  AU and CLAP hand the plug-in the message itself and need none of this.
#
# The code is added to juce_audio_plugin_client_VST3.cpp in place, once, under #if ASERIES_VST3_CHANNEL_PROGRAMS (so another
# plug-in built from the same JUCE checkout is unchanged).

function(aseries_patch_juce_vst3 juce_dir)
  set(file "${juce_dir}/modules/juce_audio_plugin_client/juce_audio_plugin_client_VST3.cpp")
  file(READ "${file}" src)
  if(src MATCHES "ASERIES_VST3_CHANNEL_PROGRAMS")
    return()
  endif()
  string(REPLACE "\r" "" src "${src}")

  # text that must be there exactly once -> what replaces it
  macro(swap from to)
    string(FIND "${src}" "${from}" first)
    string(FIND "${src}" "${from}" last REVERSE)
    if(first EQUAL -1 OR NOT first EQUAL last)
      message(FATAL_ERROR "A-Series: ${file} is not JUCE 7.0.12's, cannot add VST3 program change (looked for: ${from})")
    endif()
    string(REPLACE "${from}" "${to}" src "${src}")
  endmacro()

  # ---- the units and the program list
  swap([==[        paramBypass               = 0x62797073  // 'byps'
    };
]==] [==[        paramBypass               = 0x62797073  // 'byps'
    };

   #if ASERIES_VST3_CHANNEL_PROGRAMS
    // one unit and one program-change parameter for each MIDI channel; all 16 use one list of 128 programs
    static constexpr Steinberg::int32 channelUnitBase = 0x41530100, channelProgramList = 0x41530001;
    static constexpr Vst::ParamID channelProgramParamBase = 0x41530000;
   #endif
]==])
  swap([==[        return parameterGroups.size() + 1;
    }
]==] [==[       #if ASERIES_VST3_CHANNEL_PROGRAMS
        return parameterGroups.size() + 1 + 16;
       #else
        return parameterGroups.size() + 1;
       #endif
    }
]==])
  swap([==[    tresult PLUGIN_API getUnitInfo (Steinberg::int32 unitIndex, Vst::UnitInfo& info) override
    {
        if (unitIndex == 0)
]==] [==[    tresult PLUGIN_API getUnitInfo (Steinberg::int32 unitIndex, Vst::UnitInfo& info) override
    {
       #if ASERIES_VST3_CHANNEL_PROGRAMS
        if (const auto ch = unitIndex - (parameterGroups.size() + 1); ch >= 0 && ch < 16)
        {
            info.id            = channelUnitBase + ch;
            info.parentUnitId  = Vst::kRootUnitId;
            info.programListId = channelProgramList;
            toString128 (info.name, "Channel " + String (ch + 1));
            return kResultTrue;
        }
       #endif

        if (unitIndex == 0)
]==])
  swap([==[            info.programListId  = getProgramListCount() > 0
                                ? static_cast<Vst::ProgramListID> (programParamID)
                                : Vst::kNoProgramListId;
]==] [==[           #if ASERIES_VST3_CHANNEL_PROGRAMS
            info.programListId  = Vst::kNoProgramListId;   // (the programs belong to the channels' units)
           #else
            info.programListId  = getProgramListCount() > 0
                                ? static_cast<Vst::ProgramListID> (programParamID)
                                : Vst::kNoProgramListId;
           #endif
]==])
  swap([==[        if (audioProcessor->getNumPrograms() > 0)
            return 1;
]==] [==[       #if ASERIES_VST3_CHANNEL_PROGRAMS
        return 1;
       #endif

        if (audioProcessor->getNumPrograms() > 0)
            return 1;
]==])
  swap([==[        if (listIndex == 0)
        {
            info.id = static_cast<Vst::ProgramListID> (programParamID);
]==] [==[       #if ASERIES_VST3_CHANNEL_PROGRAMS
        if (listIndex == 0)
        {
            info.id = channelProgramList;
            info.programCount = 128;
            toString128 (info.name, "Programs");
            return kResultTrue;
        }
       #endif

        if (listIndex == 0)
        {
            info.id = static_cast<Vst::ProgramListID> (programParamID);
]==])
  swap([==[        if (listId == static_cast<Vst::ProgramListID> (programParamID)
            && isPositiveAndBelow ((int) programIndex, audioProcessor->getNumPrograms()))
]==] [==[       #if ASERIES_VST3_CHANNEL_PROGRAMS
        if (listId == channelProgramList && isPositiveAndBelow ((int) programIndex, 128))
        {
            toString128 (name, String (programIndex + 1).paddedLeft ('0', 3));
            return kResultTrue;
        }
       #endif

        if (listId == static_cast<Vst::ProgramListID> (programParamID)
            && isPositiveAndBelow ((int) programIndex, audioProcessor->getNumPrograms()))
]==])
  swap([==[    tresult PLUGIN_API getUnitByBus (Vst::MediaType, Vst::BusDirection, Steinberg::int32, Steinberg::int32, Vst::UnitID& unitId) override
    {
        unitId = Vst::kRootUnitId;
]==] [==[    tresult PLUGIN_API getUnitByBus ([[maybe_unused]] Vst::MediaType type, [[maybe_unused]] Vst::BusDirection dir, Steinberg::int32,
                                     [[maybe_unused]] Steinberg::int32 channel, Vst::UnitID& unitId) override
    {
       #if ASERIES_VST3_CHANNEL_PROGRAMS
        if (type == Vst::kEvent && dir == Vst::kInput && isPositiveAndBelow ((int) channel, 16))
        {
            unitId = channelUnitBase + channel;
            return kResultOk;
        }
       #endif

        unitId = Vst::kRootUnitId;
]==])

  # ---- the 16 parameters, in the edit controller
  swap([==[            initialiseMidiControllerMappings();
           #endif
]==] [==[            initialiseMidiControllerMappings();
           #endif

           #if ASERIES_VST3_CHANNEL_PROGRAMS
            for (int c = 0; c < 16; ++c)
                parameters.addParameter (new Vst::RangeParameter (toString ("Program Ch " + String (c + 1)),
                                                                  JuceAudioProcessor::channelProgramParamBase + (Vst::ParamID) c,
                                                                  nullptr, 1, 128, 1, 127,
                                                                  Vst::ParameterInfo::kCanAutomate | Vst::ParameterInfo::kIsProgramChange
                                                                      | Vst::ParameterInfo::kIsList,
                                                                  JuceAudioProcessor::channelUnitBase + c));
           #endif
]==])

  # ---- a change of one of them, in the processor: the program change again
  swap([==[                const auto numPoints  = paramQueue->getPointCount();

]==] [==[                const auto numPoints  = paramQueue->getPointCount();

               #if ASERIES_VST3_CHANNEL_PROGRAMS
                if (const auto ch = (int64) vstParamID - (int64) JuceAudioProcessor::channelProgramParamBase; ch >= 0 && ch < 16)
                {
                    for (Steinberg::int32 point = 0; point < numPoints; ++point)
                        if (const auto change = getPointFromQueue (paramQueue, point))
                            midiBuffer.addEvent (MidiMessage::programChange ((int) ch + 1, jlimit (0, 127, roundToInt (change->value * 127.0))),
                                                 change->offsetSamples);

                    continue;
                }
               #endif

]==])

  file(WRITE "${file}" "${src}")
  message(STATUS "A-Series: added VST3 program change to JUCE's wrapper")
endfunction()
