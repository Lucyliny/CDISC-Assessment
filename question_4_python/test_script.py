import python_solution_code #import the solution script

# ClinicalTrialDataAgent is the function that uses LLM to parse a user's question into a Structured JSON Output 
# ClinicalTrialDataAgent output containing: 
  # target_column: The column to filter.
  # filter_value: The value to search for (extracted from the question).
  
# n_usubjid_apply_filter is the function that takes the LLM's output and applies the actual Pandas filter to the ae dataframe
# n_usubjid_apply_filter output containing: 
  # Count of unique subjects: count of unique subjects (USUBJID).
  # List of the subject IDs: list of the matching unique subjects (USUBJID) IDs.

question1 = "Give me the subjects who had Adverse events of Moderate severity."
llm_output1 = ClinicalTrialDataAgent(question1)
print(llm_output1)

n_subject_result1 = n_usubjid_apply_filter(ClinicalTrialDataAgent(question1))
print(n_subject_result1)


question2 = "Show me the number of subjects that have AEs of headache."
llm_output2 = ClinicalTrialDataAgent(question2)
print(llm_output2)

n_subject_result2 = n_usubjid_apply_filter(ClinicalTrialDataAgent(question2))
print(n_subject_result2)


question3 = "Show me the subjects that has AE associated with the Cardiac (cardiovascular) body system"
llm_output3 = ClinicalTrialDataAgent(question3)
print(llm_output3)

n_subject_result3 = n_usubjid_apply_filter(ClinicalTrialDataAgent(question3))
print(n_subject_result3)
