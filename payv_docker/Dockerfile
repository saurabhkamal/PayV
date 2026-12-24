# 1. Start from a small official Python image
FROM python:3.12-slim

# 2. Work inside /app in the container
WORKDIR /app

# 3. Install the packages first (Docker caches this layer,
#    so later builds skip it unless requirements.txt changes)
COPY app/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 4. Copy the app code
COPY app/ .

# 5. The port the app listens on inside the container
EXPOSE 8000

# 6. Start the API (0.0.0.0 so it can be reached from outside the container)
CMD [ "uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000" ]

