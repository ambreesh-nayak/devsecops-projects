.PHONY: install test lint sonar run docker-build up down tf-plan k8s-apply helm-install

install:
	pip install -r app/requirements-dev.txt

test:
	pytest -q app

lint:
	flake8 app --max-line-length 100

sonar:
	docker compose -f sonar/compose.yaml up -d
	./sonar/scan.sh

run:
	python app/main.py

docker-build:
	docker build -t devsecops-app:local .

up:
	docker compose up --build -d

down:
	docker compose down

tf-plan:
	cd terraform && terraform init && terraform plan

k8s-apply:
	kubectl apply -k k8s

helm-install:
	helm upgrade --install devops-app helm/devops-app -n devops-app --create-namespace
