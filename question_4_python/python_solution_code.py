import os
from dotenv import load_dotenv
from pydantic import BaseModel, Field
from langchain_openai import ChatOpenAI
from langchain_core.prompts import ChatPromptTemplate
import pandas as pd
import json

# Loads the open api key from the .env file, note that the .env file is not shared in this repo for privacy
load_dotenv()  

# pick llm to use
llm_openai = ChatOpenAI(model="gpt-4.1",temperature=0)


# 1 - define SDTM AE schema dictionary describing the relevant columns (AESEV, AETERM, AESOC, etc.)
AE_SCHEMA_DICT = {
    "STUDYID": {
        "type": "string",
        "description": "Unique identifier for a study.",
    },
    "USUBJID": {
        "type": "string",
        "description": "Unique subject identifier across the entire submission.",
    },
    "AESEQ": {
        "type": "integer",
        "description": "Sequence number given to ensure uniqueness of subject records within a domain.",
    },
    "AETERM": {
        "type": "string",
        "description": "Reported term for the adverse event (verbatim text recorded by the investigator).",
    },
    "AESOC": {
        "type": "string",
        "description": "Dictionary-derived. Primary System Organ Class (MedDRA SOC). Will be the same as AEBODSYS if the primary SOC was used for analysis.",
    },
    "AESEV": {
        "type": "categorical",
        "description": "Severity or intensity of the adverse event.",
        "allowed_values": ["MILD", "MODERATE", "SEVERE"],
    }
}


# Define structured JSON output schema
class json_Output(BaseModel):
    target_column: str = Field(description="The column to filter. Exact column name from AE_SCHEMA_DICT.")
    filter_value: str = Field(description="The value to search for (extracted from the question).")

# apply structure to the llm output
structured_llm = llm_openai.with_structured_output(
    json_Output,
    method="json_schema"
)


# 2 - LLM Implementation:
# Create a function ClinicalTrialDataAgent, output Structured JSON Output
def ClinicalTrialDataAgent(user_question: str):

    schema_description = json.dumps(
        AE_SCHEMA_DICT,
        indent=2
    )
    
    prompt = ChatPromptTemplate.from_messages([
      (
        "system",
        """
        You are a Clinical Trial Data Agent.

        Your task is to translate natural language questions into structured JSON Output.

        DATASET SCHEMA:
        {schema}
    
        Instructions:
        1. Identify the relevant columns for the question.
        2. Extract filtering value from the question.
        3. Return the exact column names defined in the dataset schema.
        4. Do not invent column names or values.
        5. For categorical columns, use the allowed values.
        6. If a question cannot be mapped to the schema, do not guess.
        """
      ),
      ("human", 
      "{question}")
    ])
    
    chain = prompt | structured_llm

    result = chain.invoke({
      "schema": schema_description,
      "question": user_question
    })

    return result.model_dump()


# 3 - Execution: 
# read in input file ae saved in the project folder
ae = pd.read_csv("ae.csv")

# write function: n_usubjid_apply_filter
# takes the LLM's output and applies the actual Pandas filter to the ae dataframe.
# return the dictionary that contains the count of unique subjects (USUBJID) and a list of the matching IDs.
def n_usubjid_apply_filter(agent_output: dict) -> dict:

    # make a copy of imported ae
    ae_copy = ae.copy()
    
    # Apply Pandas filter
    target_column = agent_output["target_column"]
    filter_value = agent_output["filter_value"]
    
    # filter: case-insensitive, exclude missing, substring
    filtered_ae = ae_copy[
       # ae[target_column].astype("string").str.upper() == filter_value.upper()
       ae[target_column].astype("string").str.contains(
         filter_value, case=False, na=False, regex=False
        )
    ]

    # Return the count of unique subjects (USUBJID) and a list of the matching IDs.
    unique_subjects = (
        filtered_ae["USUBJID"]
        .dropna()
        .unique()
        .tolist()
    )

    return {
        "Count of unique subjects": len(unique_subjects),
        "List of the subject IDs": unique_subjects
    }
