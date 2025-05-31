mkdir -p $HOME/tmp
helmfile template > $HOME/tmp/rendered.yaml
ytt -f $HOME/tmp/rendered.yaml -f patch.yaml > $HOME/tmp/final.yaml
kubectl apply -n ox8 -f $HOME/tmp/final.yaml
