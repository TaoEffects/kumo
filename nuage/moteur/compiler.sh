#!/bin/bash
# compiler.sh VERSION SCHEME JOBS [VARIANTE] : compile dans sortie-VERSION[-VARIANTE], réglages a8.xcconfig + a8-VARIANTE.xcconfig
W=${CHANTIER:-$PWD}; V=$1${4:+-$4}; X=$W/a8.xcconfig; [ -n "$4" ] && X=$W/a8-$4.xcconfig; cd $W/src-$1
XCODE_XCCONFIG_FILE=$X xcodebuild -workspace WebKit.xcworkspace -scheme "$2" -configuration Release -sdk macosx -arch arm64 -jobs $3 \
 -derivedDataPath $W/derive-$V SYMROOT=$W/sortie-$V OBJROOT=$W/sortie-$V/obj -IDEBuildingContinueBuildingAfterErrors=YES -skipMacroValidation -skipPackagePluginValidation build > $W/compile-$V.log 2>&1
echo "rc=$?"; grep -E "(error|Error):" $W/compile-$V.log | sed "s#$W/##g" | sort | uniq -c | sort -rn | cut -c1-260 | head -45; grep -E "^\*\* BUILD" $W/compile-$V.log; sed -n '/The following build commands failed/,$p' $W/compile-$V.log | cut -c1-230 | head -20; df -h $W | tail -1
