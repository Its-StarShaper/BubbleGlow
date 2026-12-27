# This script is known to work on Arch Linux!
# (yes StarShaper uses arch btw she abanddoned Windows long time ago <3)
# Also those scripts only work in bash. We don't have an official Fish installer :(

# All distros (LEAVE THIS ALONE)
# --------------------------------------
echo --------------------------------------
echo     󰗣  BubbleGlow Installer  󰗣 
echo --------------------------------------
cat ./../credits.txt
echo --------------------------------------
echo Here we will test sudo.
echo You must be an administrator or have permission from one.
echo You will get a sudo prompt.
sudo echo sudo worked! # THIS IS THE WORST SUDO CHECK ARGHHHHHH
echo Continuing to Distro-specific instructions... # somebody please open a github issue if you hate the no-check-error functionality, or even better, fork the repo, add it yourself, then request me to do a merge
# --------------------------------------


# if [[sed -n 's/^ID="\?\([^"]*\)"\?$/\1/p' /etc/os-release ]] = "arch"

if [[ ! -r /etc/os-release ]]; then
    echo "Cannot read /etc/os-release" >&2
    exit 1
fi
source /etc/os-release
ids=" ${ID:-} ${ID_LIKE:-} "
case "$ids" in
    *" debian "*|*" ubuntu "*)
        family=debian
        ;;
    *" rhel "*|*" fedora "*|*" centos "*)
        family=rhel
        ;;
    *" arch "*)
        family=archbtw
        ;;
    *" suse "*|*" opensuse "*)
        family=suse
        ;;
    *)
        family=unknown
        ;;
esac

if [[family == debian ]]; then
    bash ./debian.sh
elif [[family == archbtw]]; then
    bash ./archbtw.sh
elif [[family == suse]]; then
    bash ./suse.sh
elif [[family == rhel]]; then
    bash ./rhel.sh
elif [[family == unknown]]; then
    echo Distro not detected. Please use install.sh instead of this script.

CURRENTUSER=$(whoami)
INSTALLDIR="/opt/bubbleglow"

echo --------------------------------------
echo Backing up files..
echo --------------------------------------

mv ~/.config/hypr ~/.config/hypr.backup
echo Backed up Hyprland config!

mv ~/.config/quickshell ~/.config/quickshell.backup
echo Backed up Quickshell config!

mv ~/.config/fastfetch ~/.config/fastfetch.backup
echo Backed up Fastfetch config!

echo --------------------------------------
echo Finished backing up files!
echo --------------------------------------
echo          Please wait!    
echo --------------------------------------
echo Installing BubbleGlow..
echo --------------------------------------
sudo mkdir $INSTALLDIR
echo Created root directory: $INSTALLDIR

sudo mkdir $INSTALLDIR/hypr
echo Created Hyprland directory: $INSTALLDIR/hypr

sudo mv ./../Hyprland/ $INSTALLDIR/hypr
echo Moved Hyprland files to directory: $INSTALLDIR/hypr

sudo mkdir $INSTALLDIR/shell
echo Created Quickshell directory: $INSTALLDIR/shell

sudo mv ./../Quickshell/ $INSTALLDIR/shell
echo Moved Quickshell files to directory: $INSTALLDIR/shell

sudo mkdir $INSTALLDIR/app
echo Created Management directory: $INSTALLDIR/app

sudo mv ./../Management/ $INSTALLDIR/app
echo Moved Management files to directory: $INSTALLDIR/app

sudo chown -R $CURRENTUSER:$CURRENTUSER $INSTALLDIR
echo Granted $CURRENTUSER permissions to BubbleGlow files!

ln -s $INSTALLDIR/hypr ~/.config
echo Connected BubbleGlow Hyprland config!

ln -s $INSTALLDIR/shell ~/.config/quickshell
echo Connected BubbleGlow Quickshell config!

